-- Claude panel: make a <C-u> print (see plugins/claudeClode.lua) read like Claude's focus view.
--
-- The print comes from Claude's transcript view, which shows every tool call with its output,
-- focus view (/focus) or not. With focus view on, hide in the print what Claude hides on
-- screen: each turn keeps your prompt, one line for the steps ("Read 2 files, ran 3 shell
-- commands") and the answer. The steps are still there: za on their line shows or hides them,
-- zR shows all of them, zM hides them again, and a / search that lands in them shows them.
-- (nvim has no folds in terminal buffers, so these are extmarks with conceal_lines.)
local M = {}

local ns = vim.api.nvim_create_namespace("claude_focus")

-- buf -> the print it shows:
--   lines, last  its text, and where the conversation ends in it
--   live         the buffer line Claude's live screen starts at, in place of the last rows
--   blocks       see parse()
--   ranges       the lines focus view leaves out: { first, last, label, turn, open }. With a
--                label, the first line shows that. turn = they're steps, open = you want them.
--   rows         the lines focus view shows, see visible()
--   width        of the panel
--   seam, top    see join()
local prints = {}

-- /focus is saved for all sessions in ~/.claude.json
function M.enabled()
  local file = io.open(vim.fn.expand("~/.claude.json"))
  local text = file and file:read("*a") or ""
  if file then
    file:close()
  end
  return text:find('"briefTranscript"%s*:%s*true') ~= nil
end

-- A block starts with a character in column 0 and runs up to the next one:
--   ❯ a prompt · ⏺ a tool call or something Claude wrote · ✻ the end of a turn
-- Some texts have their time and model on the line above, right-aligned: a "stamp".
local NOTICES = { "Background command", "Background agent", "Background task", "Agent", "Monitor", "Dynamic workflow" }

local function parse(lines, first, last)
  local blocks = {}
  for i = first, last do
    local line, b = lines[i], blocks[#blocks]
    local stamp = line:find("^%s%s+%d%d?:%d%d") and vim.startswith(lines[i + 1] or "", "⏺")
    if stamp or line:find("^%S") then
      local text = line:match("^⏺%s*(.*)")
      local kind = stamp and "stamp" or text and "text" or "other"
      if vim.startswith(line, "∴") then
        kind = "step" -- thinking
      end
      for _, notice in ipairs(NOTICES) do
        kind = text and vim.startswith(text, notice .. ' "') and "notice" or kind
      end
      blocks[#blocks + 1] = { kind = kind, first = i, last = i, text = text or line }
    elseif b and line:find("%S") then
      -- A tool call has its result (⎿) right under it. A text can quote one further down.
      if line:find("^  ⎿") then
        b.result = b.result or i
        if
          b.kind == "text" and (i == b.last + 1 or b.text:find("^[%w_%-%.: ]*%w%(") or b.text:find("(MCP)(", 1, true))
        then
          b.kind = "step"
        end
      end
      if i <= b.first + 2 and not b.result then
        b.text = b.text .. " " .. vim.trim(line) -- the name of the tool or file can wrap
      end
      b.last = i
    end
  end
  for _, b in ipairs(blocks) do -- still running: no result yet
    if b.kind == "text" and b.text:find("^%u%a+%(") and lines[b.last]:find("%)%s*$") then
      b.kind = "step"
    end
  end
  return blocks
end

-- "Read 2 files, ran 3 shell commands", in Claude's words. Nil if there are only thoughts.
local function summary(steps)
  local ALIAS = {
    Update = "Edit",
    Write = "Edit",
    Create = "Edit",
    Search = "Grep",
    Glob = "Grep",
    Explore = "Agent",
    Plan = "Agent",
  }
  local count, order, seen = {}, {}, {}
  for _, step in ipairs(steps) do
    local server = step.text:match("^(.-) %- .*%(MCP%)") -- "jira - Get issue (MCP)(id: …)"
    local name = server and "mcp:" .. server or vim.trim(step.text:match("^([^(]+)%(") or "")
    name = ALIAS[name] or name:find("^%l") and not server and "Agent" or name
    local again = (name == "Read" or name == "Edit") and seen[step.text] -- the same file
    seen[step.text] = true
    if name ~= "" and not again then
      if not count[name] then
        order[#order + 1] = name
      end
      count[name] = (count[name] or 0) + 1
    end
  end
  if count.Bash then -- always last
    order = vim.tbl_filter(function(name)
      return name ~= "Bash"
    end, order)
    order[#order + 1] = "Bash"
  end
  local function plural(n, word)
    return ("%d %s%s"):format(n, word, n == 1 and "" or "s")
  end
  local parts = {}
  for _, name in ipairs(order) do
    local n, server = count[name], name:match("^mcp:(.*)")
    parts[#parts + 1] = server and ("called %s%s"):format(server, n > 1 and (" %d times"):format(n) or "")
      or name == "Bash" and "ran " .. plural(n, "shell command")
      or name == "Agent" and "ran " .. plural(n, "agent")
      or name == "Read" and "read " .. plural(n, "file")
      or name == "Edit" and "edited " .. plural(n, "file")
      or name == "Grep" and "searched " .. plural(n, "time")
      or name .. (n > 1 and " ×" .. n or "")
  end
  local text = table.concat(parts, ", ")
  return text ~= "" and text:sub(1, 1):upper() .. text:sub(2) or nil
end

-- What focus view leaves out of each turn: all but what Claude wrote after its last step, or,
-- if it was cut short or is still at work, the last thing it wrote.
local function find_ranges(blocks)
  local ranges, turn = {}, {}

  local function finish()
    local steps, from, to, after_step = {}, #turn + 1, #turn, true -- turn[from..to] stays
    for i, b in ipairs(turn) do
      if b.kind == "step" then
        steps[#steps + 1], after_step = b, true
      elseif b.kind == "text" then
        from, to, after_step = after_step and i or from, i, false
      end
    end
    local function hide(first, last, label, steps_of)
      if first <= last then
        ranges[#ranges + 1] = { first = turn[first].first, last = turn[last].last, label = label, turn = steps_of }
      end
    end
    if #steps > 0 then
      local label, before = summary(steps), from - 1
      if before > 0 and turn[before].kind == "stamp" then
        hide(before, before)
        before = before - 1
      end
      hide(1, before, label, turn)
      hide(to + 1, #turn, before == 0 and label or nil, turn)
    else
      from, to = 1, #turn
    end
    for i = from, to do
      if turn[i].kind == "stamp" then
        hide(i, i)
      end
    end
    turn = {}
  end

  for _, b in ipairs(blocks) do
    if b.kind == "other" then
      finish()
      if b.result and vim.startswith(b.text, "✻") then -- files Claude reread after compacting
        ranges[#ranges + 1] = { first = b.result, last = b.last }
      end
    else
      if b.kind == "notice" and #turn > 0 and turn[#turn].kind == "text" then
        finish() -- a background task woke Claude up after its answer: a new turn, no prompt
      end
      turn[#turn + 1] = b
    end
  end
  finish()
  table.sort(ranges, function(a, b)
    return a.first < b.first
  end)
  return ranges
end

-- The lines left with the ranges hidden, without the blank ones: { line, text, range }, with
-- range for a steps line.
local function visible(lines, last, ranges)
  local rows, i, r = {}, 1, 1
  while i <= last do
    local range = ranges[r]
    if range and range.first <= i then
      if range.label then
        rows[#rows + 1] = { line = range.first, text = range.label, range = range }
      end
      i, r = math.max(i, range.last + 1), r + 1
    else
      local text = vim.trim((lines[i]:gsub("\194\160", " ")))
      if text ~= "" then
        rows[#rows + 1] = { line = i, text = text }
      end
      i = i + 1
    end
  end
  return rows
end

-- Where the live screen picks up the print: its top rows are among the last ones of the print.
-- Returns the indexes in both lists of the first row they share, and how many follow. Takes
-- more than a line that happens to be in both, like a link: what's hidden on that would be lost.
local function align(rows, live)
  local function same(r, l)
    r, l = rows[r], live[l]
    -- the end of a turn can have more on the live screen ("· 1 message hidden")
    return r and l and (r.range or r.text == l.text or vim.startswith(r.text, "✻") and vim.startswith(l.text, r.text))
  end
  for first = 1, #live do
    local best, r, l, n, texts = 7, nil, first, 0, 0
    for start = #rows, math.max(1, #rows - #live - 20), -1 do
      local k, score, count = 0, 0, 0
      while not rows[start].range and same(start + k, l + k) do
        if not rows[start + k].range then
          score, count = score + #rows[start + k].text, count + 1
        end
        k = k + 1
      end
      if score > best then
        best, r, n, texts = score, start, k, count
      end
    end
    local to_the_end = r and r + n > #rows
    if r and (to_the_end or texts >= (first <= 3 and 2 or 5) or vim.startswith(rows[r].text, "❯")) then
      while r > 1 and l > 1 and same(r - 1, l - 1) do -- a steps line on top
        r, l, n = r - 1, l - 1, n + 1
      end
      return r, l, n
    end
  end
end

-- The lines of a range that are in the buffer and hidden when it's closed
local function extent(p, range)
  return range.first + (range.label and 1 or 0), math.min(range.last, p.live - 1)
end

local function draw(buf, range)
  local p = prints[buf]
  for _, id in ipairs(range.marks or {}) do
    vim.api.nvim_buf_del_extmark(buf, ns, id)
  end
  range.marks = {}
  if range.open or range.first >= p.live then
    return
  end
  local first, last = extent(p, range)
  if first <= last then
    range.marks[1] = vim.api.nvim_buf_set_extmark(buf, ns, first - 1, 0, { end_row = last - 1, conceal_lines = "" })
  end
  if range.label then
    local text = "  " .. range.label -- over the whole line, whatever is on it
    text = #text > p.width and vim.fn.strcharpart(text, 0, p.width - 1) .. "…" or text .. (" "):rep(p.width - #text)
    range.marks[#range.marks + 1] = vim.api.nvim_buf_set_extmark(buf, ns, range.first - 1, 0, {
      virt_text = { { text, "Comment" } },
      virt_text_pos = "overlay",
      hl_mode = "replace",
    })
  end
end

-- Join the print to the live screen, which took the place of its last rows. The two rarely
-- meet exactly. With a short last answer the screen repeats the end of the print: hide that.
-- With a long one it starts further down, as the prompt box is taller than the transcript's
-- footer: show the rows in between as virtual lines. Done again when the screen scrolls, so
-- nothing goes missing as Claude answers on.
local function join(buf)
  local p = prints[buf]
  local screen = vim.api.nvim_buf_get_lines(buf, p.live - 1, -1, false)
  local live = visible(screen, #screen, {})
  local r, l, n = align(p.rows, live)
  if not r and p.joined and not p.top then
    return -- still nothing in common
  end
  if p.joint then
    vim.api.nvim_buf_del_extmark(buf, ns, p.joint)
  end
  local moved_on = p.joined and not r -- the whole print has scrolled off the screen
  p.joint, p.joined, p.seam, p.twins = nil, true, nil, {}
  p.top = r and { line = p.live + live[l].line - 1, text = screen[live[l].line] }
  for k = 0, (n or 0) - 1 do -- steps lines of the print that are on the screen
    p.twins[p.live + live[l + k].line - 1] = p.rows[r + k].range
  end

  local line = r and p.rows[r].line or p.last + 1 -- the first one the screen has
  local blank_top = not screen[1]:find("%S")
  if line < p.live then
    for _, range in ipairs(p.ranges) do
      if range.turn and range.open and range.first < p.live and range.last >= line then
        return -- you asked to see some of it
      end
    end
    while blank_top and line > 1 and not p.lines[line - 1]:find("%S") do
      line = line - 1
    end
    p.seam = line
    p.joint = vim.api.nvim_buf_set_extmark(buf, ns, line - 1, 0, { end_row = p.live - 2, conceal_lines = "" })
    return
  end

  local between, upto = {}, p.live - 1
  local function add(text, hl)
    between[#between + 1] = { { text, hl } }
  end
  for _, row in ipairs(p.rows) do
    if row.line >= p.live and row.line < line then
      if row.line > upto + 1 and (#between > 0 or p.lines[p.live - 1]:find("%S")) then
        add("") -- blank or hidden lines
      end
      add(row.range and "  " .. row.text or p.lines[row.line], row.range and "Comment" or "Normal")
      upto = row.range and row.range.last or row.line
    end
  end
  if moved_on then
    add("")
    add("  ⋯ more now: i, then <C-u>", "Comment")
  end
  if #between > 0 then
    if line > upto + 1 and not blank_top then
      add("")
    end
    p.joint = vim.api.nvim_buf_set_extmark(buf, ns, p.live - 1, 0, { virt_lines = between, virt_lines_above = true })
  end
end

-- The hidden lines around a line: first, last, and their range (none if the screen has them)
local function hidden_at(p, line)
  for _, range in ipairs(p.ranges) do
    local first, last = extent(p, range)
    if not range.open and line >= first and line <= last then
      return first, last, range
    end
  end
  if p.seam and line >= p.seam and line < p.live then
    return p.seam, p.live - 1
  end
end

-- lines = the whole print, up to and including Claude's footer, as it was in the buffer before
-- the live screen came back. stray = lines on top that were left from before.
function M.apply(buf, win, lines, stray)
  M.clear(buf)
  local last = #lines
  while last > 0 and not vim.startswith(lines[last], "──") do
    last = last - 1 -- the footer, and the rule above it
  end
  last = last - 1
  local width, height = vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win)
  local live = #lines - height + 1
  if last <= stray or live <= 1 then
    return
  end
  local blocks = parse(lines, stray + 1, last)
  local ranges = find_ranges(blocks)
  if stray > 0 then
    table.insert(ranges, 1, { first = 1, last = stray })
  end
  local p = { lines = lines, last = last, live = live, blocks = blocks, ranges = ranges, width = width }
  p.rows = visible(lines, last, ranges)
  prints[buf] = p
  vim.wo[win][0].conceallevel = 2
  vim.wo[win][0].concealcursor = "nvc"
  for _, range in ipairs(ranges) do
    draw(buf, range)
  end
  join(buf)

  local waiting = false
  vim.api.nvim_buf_attach(buf, false, {
    on_lines = function()
      if prints[buf] ~= p then
        return true -- typing again, or a newer print
      end
      if waiting or p.top and vim.api.nvim_buf_get_lines(buf, p.top.line - 1, p.top.line, false)[1] == p.top.text then
        return
      end
      waiting = true
      vim.defer_fn(function() -- it redraws in pieces
        waiting = false
        local w = vim.fn.bufwinid(buf)
        -- resized: a new print is on its way
        local same_size = w ~= -1
          and vim.api.nvim_win_get_width(w) == width
          and vim.api.nvim_win_get_height(w) == height
        if prints[buf] == p and same_size then
          join(buf)
        end
      end, 60)
    end,
  })
end

function M.clear(buf)
  prints[buf] = nil
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
end

-- A place in the print, to find it in the next one, of another width: its block and how far
-- into it. Nil if nothing is hidden in this panel.
function M.place(buf, line)
  local p = prints[buf]
  if p and line >= p.live then
    return { from_end = vim.api.nvim_buf_line_count(buf) - line }
  end
  for i = p and #p.blocks or 0, 1, -1 do
    local first, next = p.blocks[i].first, p.blocks[i + 1] and p.blocks[i + 1].first or p.last + 1
    if line >= first or i == 1 then
      return { block = i, part = math.max(0, line - first) / (next - first) }
    end
  end
end

function M.find(buf, place)
  local p = prints[buf]
  if p and place and place.from_end then
    return math.max(1, vim.api.nvim_buf_line_count(buf) - place.from_end)
  end
  local block = p and place and p.blocks[place.block]
  if block then
    local next = p.blocks[place.block + 1]
    return block.first + math.floor(place.part * ((next and next.first or p.last + 1) - block.first) + 0.5)
  end
end

function M.attach(buf)
  M.clear(buf)

  -- Leave hidden lines, to the next ones shown in the direction the cursor was going.
  local function leave_hidden(down)
    local p, line = prints[buf], vim.fn.line(".")
    local first, last = hidden_at(p, line)
    if not first then
      return
    end
    while first do
      line = down and last + 1 or first - 1
      if line < 1 then
        line, down = 1, true
      end
      first, last = hidden_at(p, line)
    end
    vim.api.nvim_win_set_cursor(0, { line, vim.fn.col(".") - 1 })
  end

  local function show(open, ranges)
    for _, range in ipairs(ranges) do
      range.open = open
      draw(buf, range)
    end
    join(buf)
    leave_hidden(false)
  end

  local function same_turn(p, range)
    return vim.tbl_filter(function(other)
      return other.turn == range.turn
    end, p.ranges)
  end

  for key, want in pairs({ za = "show or hide", zo = "show", zc = "hide" }) do
    vim.keymap.set("n", key, function()
      local p, line = prints[buf], vim.fn.line(".")
      local range = p and p.twins[line]
      for _, r in ipairs(p and p.ranges or {}) do
        range = r.turn and line >= r.first and line <= r.last and line < p.live and r or range
      end
      if not range or want == "show" and range.open or want == "hide" and not range.open then
        return
      end
      local turn, open = same_turn(p, range), not range.open
      show(open, turn)
      line = turn[1].label and turn[1].first or range.first
      for twin, r in pairs(p.twins) do
        line = not open and p.seam and line >= p.seam and r == turn[1] and twin or line
      end
      vim.api.nvim_win_set_cursor(0, { line, 0 })
    end, { buffer = buf, desc = "Claude's steps on this line: " .. want })
  end
  for key, open in pairs({ zR = true, zM = false }) do
    vim.keymap.set("n", key, function()
      if prints[buf] then
        show(open, prints[buf].ranges)
      end
    end, { buffer = buf, desc = (open and "Show" or "Hide") .. " all of Claude's steps" })
  end

  -- j, <C-d> and so on go over hidden lines. A search that lands in them shows them.
  local previous = 1
  vim.api.nvim_create_autocmd("CursorMoved", {
    group = vim.api.nvim_create_augroup("claude_focus_" .. buf, { clear = true }),
    buffer = buf,
    callback = function()
      local p, line = prints[buf], vim.fn.line(".")
      local first, _, range
      if p then
        first, _, range = hidden_at(p, line)
      end
      if first then
        local pattern = vim.fn.getreg("/")
        local hit = vim.v.hlsearch == 1
          and math.abs(line - previous) > 1
          and vim.fn.match(vim.fn.getline(line), pattern) >= 0
        if hit and range and range.turn then
          show(true, same_turn(p, range))
        else
          leave_hidden(line >= previous)
          if hit and line >= previous then
            vim.fn.search(pattern, "cW") -- the same text, on the live screen
          end
        end
      end
      previous = vim.fn.line(".")
    end,
  })
end

return M
