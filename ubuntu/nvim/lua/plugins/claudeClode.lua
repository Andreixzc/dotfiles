return {
  "greggh/claude-code.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim", -- Required for git operations
  },
  config = function()
    require("claude-code").setup({
      -- Terminal window settings
      window = {
        split_ratio = 0.3, -- Percentage of screen for the terminal window (height for horizontal, width for vertical splits)
        position = "botright vsplit", -- Position of the window: "botright", "topleft", "vertical", "float", etc.
        enter_insert = true, -- Whether to enter insert mode when opening Claude Code
        hide_numbers = true, -- Hide line numbers in the terminal window
        hide_signcolumn = true, -- Hide the sign column in the terminal window

        -- Floating window configuration (only applies when position = "float")
        float = {
          width = "80%", -- Width: number of columns or percentage string
          height = "80%", -- Height: number of rows or percentage string
          row = "center", -- Row position: number, "center", or percentage string
          col = "center", -- Column position: number, "center", or percentage string
          relative = "editor", -- Relative to: "editor" or "cursor"
          border = "rounded", -- Border style: "none", "single", "double", "rounded", "solid", "shadow"
        },
      },
      -- File refresh settings
      refresh = {
        enable = true, -- Enable file change detection
        updatetime = 100, -- updatetime when Claude Code is active (milliseconds)
        timer_interval = 1000, -- How often to check for file changes (milliseconds)
        show_notifications = false, -- Show notification when files are reloaded
      },
      -- Git project settings
      git = {
        use_git_root = true, -- Set CWD to git root when opening Claude Code (if in git project)
      },
      -- Shell-specific settings
      shell = {
        separator = "&&", -- Command separator used in shell commands
        pushd_cmd = "pushd", -- Command to push directory onto stack (e.g., 'pushd' for bash/zsh, 'enter' for nushell)
        popd_cmd = "popd", -- Command to pop directory from stack (e.g., 'popd' for bash/zsh, 'exit' for nushell)
      },
      -- Command settings
      -- Fullscreen renderer: Claude redraws the whole conversation at the new width when
      -- the panel is resized. The classic one ('{"tui":"default"}') kept the conversation in
      -- nvim's scrollback for Normal mode, but never rewrapped what had already scrolled up,
      -- and narrowing the panel left duplicate copies. Normal mode still works: <C-u>/<C-b>
      -- print the conversation into the buffer first (see the end of this file).
      -- Wheel acceleration off: one wheel event scrolls one row, which the smooth wheel at
      -- the end of this file relies on.
      command = [[claude --settings '{"tui":"fullscreen","wheelScrollAccelerationEnabled":false}']],
      -- Command variants
      command_variants = {
        -- Conversation management
        continue = "--continue", -- Resume the most recent conversation
        resume = "--resume", -- Display an interactive conversation picker

        -- Output options
        verbose = "--verbose", -- Enable verbose logging with full turn-by-turn output
      },
      -- Keymaps
      keymaps = {
        toggle = {
          normal = "<C-,>", -- Normal mode keymap for toggling Claude Code, false to disable
          terminal = "<C-,>", -- Terminal mode keymap for toggling Claude Code, false to disable
          variants = {
            continue = "<leader>cC", -- Normal mode keymap for Claude Code with continue flag
            verbose = "<leader>cV", -- Normal mode keymap for Claude Code with verbose flag
          },
        },
        window_navigation = true, -- Enable window navigation keymaps (<C-h/j/k/l>)
        scrolling = false, -- Its <C-b> would skip the print below; <C-u>/<C-b> are mapped at the end of this file
      },
    })

    -- Cleared here, so this function can run again in an nvim with Claude panels open.
    local group = vim.api.nvim_create_augroup("claude_panel", { clear = true })
    local focus = require("config.claude_focus") -- hides the tool calls in a <C-u> print

    -- Keep the <C-u> reading position in the Claude panel. Entering terminal mode snaps
    -- the panel to the bottom, and the plugin forces it on FocusGained (Alt+Tab back),
    -- CmdLineLeave (after a / search) and WinEnter (back from a code window).
    -- Re-register its focus autocmd (rebuilt on every toggle) without the first two.
    local keymaps = require("claude-code.keymaps")
    local setup_terminal_navigation = keymaps.setup_terminal_navigation
    keymaps.setup_terminal_navigation = function(...)
      setup_terminal_navigation(...)
      for _, au in ipairs(vim.api.nvim_get_autocmds({ event = "FocusGained" })) do
        if (au.group_name or ""):find("^ClaudeCodeTerminalFocus_") then
          vim.api.nvim_del_autocmd(au.id)
          vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter", "WinLeave" }, {
            group = au.group,
            callback = au.callback,
            desc = au.desc,
          })
        end
      end
    end

    -- WinEnter: skip it only if the panel was left mid-read, i.e. the cursor had moved
    -- off the line where terminal mode was last left (the prompt). Left while typing,
    -- it still comes back in terminal mode. Counted from the end of the buffer: the
    -- prompt stays put there while <C-u> prints the conversation above it.
    local claude_code = require("claude-code")
    local force_insert_mode = claude_code.force_insert_mode
    claude_code.force_insert_mode = function()
      if not vim.b.claude_reading then
        force_insert_mode()
      end
    end
    vim.api.nvim_create_autocmd({ "TermLeave", "TermEnter", "WinLeave" }, {
      group = group,
      callback = function(ev)
        if vim.bo[ev.buf].buftype ~= "terminal" or not vim.api.nvim_buf_get_name(ev.buf):find("claude") then
          return
        end
        local b = vim.b[ev.buf]
        if ev.event == "TermLeave" then
          b.claude_prompt_from_end = vim.fn.line("$") - vim.fn.line(".")
        elseif ev.event == "TermEnter" then
          b.claude_reading = false
        else
          b.claude_reading = vim.fn.mode() ~= "t" and vim.fn.line("$") - vim.fn.line(".") ~= b.claude_prompt_from_end
        end
      end,
    })

    -- Read the conversation in Normal mode like a regular buffer. The fullscreen renderer
    -- keeps the conversation inside Claude, so the terminal buffer only holds the visible
    -- screen. <C-u>/<C-b> first have Claude print the whole conversation into the buffer at
    -- the panel's current width (its transcript view, Ctrl+O, then [ "print to scrollback"),
    -- then scroll. Going back to typing drops that copy, so the next <C-u> prints a fresh
    -- one; resizing the panel while reading reprints it at the new size.
    local snapshots = {} -- buf -> { state = "pending" | "ready", size = "<width>x<height>" }

    local function is_claude(buf)
      return vim.bo[buf].buftype == "terminal" and vim.api.nvim_buf_get_name(buf):find("claude") ~= nil
    end

    local function size(win)
      return vim.api.nvim_win_get_width(win) .. "x" .. vim.api.nvim_win_get_height(win)
    end

    -- The transcript's footer: "Showing detailed transcript · ctrl+o to toggle · …", with a
    -- status in front while Claude works or asks something ("working · Showing …"). Claude
    -- cuts it with "…" to fit the panel: under 36 columns only "Showing detailed tra…" or
    -- less is left (the panel opens at 29 in a 99-column window), so its beginning counts.
    local FOOTER = "Showing detailed transcript"
    local function is_footer(line)
      if line:find(FOOTER, 1, true) then
        return true
      end
      local cut = line:match("^%s+(.-)%s*…")
      cut = cut and (cut:match("^[%l ]+ · (.*)") or cut)
      return cut ~= nil and #cut >= 3 and vim.startswith(FOOTER, cut)
    end

    -- It's among the last lines with anything on them: at the bottom of the transcript view,
    -- or right under a print that doesn't fill the screen.
    local function in_transcript(buf)
      local lines, seen = vim.api.nvim_buf_get_lines(buf, -vim.o.lines - 1, -1, false), 0
      for i = #lines, 1, -1 do
        if lines[i]:find("%S") then
          if is_footer(lines[i]) then
            return true
          end
          seen = seen + 1
          if seen == 3 then
            break
          end
        end
      end
      return false
    end

    -- Poll cond every 20ms until it holds or timeout_ms passes, then call done(ok). Never
    -- called if the panel is closed meanwhile.
    local function wait_for(buf, cond, timeout_ms, done)
      local timer, waited = vim.uv.new_timer(), 0
      timer:start(20, 20, vim.schedule_wrap(function()
        if timer:is_closing() then
          return
        end
        if not vim.api.nvim_buf_is_valid(buf) then
          return timer:close()
        end
        waited = waited + 20
        local ok = cond(waited)
        if ok or waited >= timeout_ms then
          timer:close()
          done(ok)
        end
      end))
    end

    local function empty_scrollback(buf) -- down to one line, nvim's minimum
      local scrollback = vim.bo[buf].scrollback
      vim.bo[buf].scrollback = 1
      vim.bo[buf].scrollback = scrollback
    end

    local function drop_snapshot(buf)
      focus.clear(buf)
      empty_scrollback(buf)
      snapshots[buf] = nil
    end

    -- Print, then call done(win), or failed() if the transcript view didn't open.
    local driving = {} -- buf -> the snapshot that is working Claude's transcript view
    local function snapshot(buf, done, failed)
      local job = vim.b[buf].terminal_job_id
      if not job or vim.fn.jobwait({ job }, 0)[1] ~= -1 then
        return
      end
      drop_snapshot(buf)
      local snap = { state = "pending" }
      snapshots[buf] = snap
      local function wanted() -- going back to typing drops it; the view still has to be closed
        return snapshots[buf] == snap
      end
      local function send(keys)
        pcall(vim.fn.chansend, job, keys) -- fails if Claude has just exited
      end
      local function step(cond, timeout_ms, next)
        wait_for(buf, function(waited) return driving[buf] ~= snap or cond(waited) end, timeout_ms, function(ok)
          if driving[buf] == snap then
            next(ok)
          end
        end)
      end

      local open
      local function close()
        local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
        if in_transcript(buf) then
          send("q") -- back to the live view
        end
        -- Claude takes the q only once it's done printing (a reprint can still be rendering
        -- behind the last print's footer), so the live view being back means it's all in.
        step(function() return not in_transcript(buf) end, 30000, function()
          driving[buf] = nil
          if not wanted() then
            return
          end
          -- Longer than when the footer came back: Claude had older tool results to load, and
          -- added the end of the complete print to one without them, so parts are in there
          -- twice and others are missing. They're loaded now: print again.
          if vim.api.nvim_buf_line_count(buf) > #lines and not snap.again then
            drop_snapshot(buf)
            snapshots[buf], snap.again = snap, true
            return open()
          end
          snap.state = "ready"
          local win = vim.fn.bufwinid(buf)
          snap.size = win ~= -1 and size(win) or nil
          if win ~= -1 and focus.enabled() then
            focus.apply(buf, win, lines, snap.stray)
          end
          done(win)
        end)
      end

      local function print_all()
        empty_scrollback(buf) -- again: the last print, typed over, may have come in since
        local before = vim.api.nvim_buf_line_count(buf)
        -- Follow the bottom while it prints. The print lands above the cursor, and a cursor
        -- left mid-buffer keeps its line number, which would leave the view at the very top.
        local win = vim.fn.bufwinid(buf)
        snap.stray = 0
        if win ~= -1 then
          vim.api.nvim_win_set_cursor(win, { before, 0 })
          snap.stray = math.max(0, before - vim.api.nvim_win_get_height(win)) -- that one line
        end
        send("[")
        -- Claude renders the whole conversation before printing it: a second or more for a
        -- long one, on a blank screen the first time. It's out once the buffer has grown and
        -- the transcript's footer is back under it. One that fits on one screen adds nothing,
        -- so after a second the footer alone will do.
        step(function(waited)
          return in_transcript(buf) and (vim.api.nvim_buf_line_count(buf) > before or waited >= 1000)
        end, 30000, close)
      end

      open = function()
        driving[buf] = snap
        if not in_transcript(buf) then -- it may be open already: Ctrl+O would close it
          send("\15") -- Ctrl+O
        end
        step(function() return in_transcript(buf) end, 2000, function(opened)
          if opened then
            return (wanted() and print_all or close)()
          end
          -- Ctrl+O is a toggle: press it again, so a transcript that opened late or wasn't
          -- recognized closes. Left open, it would swallow what you type next.
          send("\15")
          driving[buf] = nil
          if wanted() then
            snapshots[buf] = nil
            if failed then
              failed()
            end
          end
        end)
      end

      if driving[buf] then -- the last print, typed over, is still closing its view
        wait_for(buf, function() return not driving[buf] end, 3000, open)
      else
        open()
      end
    end

    -- Plan B when the transcript view doesn't open (a menu has the keyboard, or an update
    -- renamed the footer): stay in terminal mode and scroll Claude's own view, like the mouse
    -- wheel does. For the next 30s the keys do that right away, without trying to print.
    local SCREENS = { ["<C-u>"] = 0.5, ["<C-b>"] = 1, ["<C-d>"] = -0.5, ["<C-f>"] = -1 }
    local live_until = {} -- buf -> vim.uv.now() until which plan B is on
    local glide -- glide(buf, mode, rows, x, y), with the smooth wheel below

    local function is_live(buf)
      return (live_until[buf] or 0) > vim.uv.now()
    end

    local function scroll_live(buf, key)
      local win = vim.fn.bufwinid(buf)
      if win ~= -1 then
        live_until[buf] = vim.uv.now() + 30000
        local rows = SCREENS[key] * vim.api.nvim_win_get_height(win)
        glide(buf, "t", rows > 0 and math.floor(rows) or math.ceil(rows), 1, 1)
      end
    end

    -- Print, then from the bottom do what the key does in a regular buffer.
    local function read(buf, key)
      snapshot(buf, function(win)
        if win ~= -1 then
          vim.api.nvim_win_call(win, function()
            vim.cmd("normal! G" .. vim.keycode(key))
          end)
        end
      end, function()
        if vim.api.nvim_get_current_buf() ~= buf then
          return
        end
        vim.notify_once("Claude's transcript view didn't open, scrolling its own view instead", vim.log.levels.INFO)
        vim.cmd.startinsert()
        vim.defer_fn(function() scroll_live(buf, key) end, 50) -- once in terminal mode
      end)
    end

    local function map_reading(buf)
      for _, key in ipairs({ "<C-u>", "<C-b>" }) do
        vim.keymap.set("t", key, function()
          if is_live(buf) then
            return scroll_live(buf, key)
          end
          vim.cmd.stopinsert()
          read(buf, key)
        end, { buffer = buf, desc = "Read Claude's conversation in Normal mode" })
        -- Left terminal mode some other way: print first; after that it's the plain key.
        -- While printing, swallow it (key repeat), the print ends with one scroll anyway.
        vim.keymap.set("n", key, function()
          local snap = snapshots[buf]
          if snap then
            return snap.state == "ready" and key or ""
          end
          vim.schedule(function() read(buf, key) end)
          return ""
        end, { buffer = buf, expr = true, desc = "Read Claude's conversation in Normal mode" })
      end
      for _, key in ipairs({ "<C-d>", "<C-f>" }) do
        vim.keymap.set("t", key, function()
          if is_live(buf) then
            scroll_live(buf, key)
            return ""
          end
          return "<C-\\><C-n>" .. key -- as in keymaps.lua
        end, { buffer = buf, expr = true, desc = "Scroll down" })
      end
    end

    vim.api.nvim_create_autocmd("TermEnter", {
      group = group,
      callback = function(ev)
        if snapshots[ev.buf] then
          drop_snapshot(ev.buf)
        end
      end,
    })

    -- Reprint after the panel's size settles, and go back to the same place: exactly with the
    -- steps hidden, in proportion otherwise.
    local resize_timer = vim.uv.new_timer()
    vim.api.nvim_create_autocmd("WinResized", {
      group = group,
      callback = function()
        for _, win in ipairs(vim.v.event.windows) do
          local buf = vim.api.nvim_win_get_buf(win)
          local snap = snapshots[buf]
          if snap and snap.state == "ready" and snap.size ~= size(win) then
            resize_timer:start(200, 0, vim.schedule_wrap(function()
              local w = vim.fn.bufwinid(buf)
              if w == -1 or snapshots[buf] ~= snap then
                return
              end
              local rows = vim.api.nvim_win_get_height(w)
              local view = vim.api.nvim_win_call(w, vim.fn.winsaveview)
              local at = (view.topline - 1) / math.max(1, vim.api.nvim_buf_line_count(buf) - rows)
              local top_place, cursor_place = focus.place(buf, view.topline), focus.place(buf, view.lnum)
              snapshot(buf, function(shown)
                if shown == -1 then
                  return
                end
                local top = focus.find(buf, top_place)
                  or math.floor(at * math.max(1, vim.api.nvim_buf_line_count(buf) - rows)) + 1
                local lnum = focus.find(buf, cursor_place) or top + view.lnum - view.topline
                vim.api.nvim_win_call(shown, function()
                  vim.fn.winrestview({ topline = top, lnum = top })
                  vim.api.nvim_win_set_cursor(0, { math.max(top, math.min(lnum, vim.fn.line("w$"))), 0 })
                end)
              end)
            end))
          end
        end
      end,
    })

    -- Smooth mouse wheel. Fullscreen Claude scrolls the conversation itself, in whole rows
    -- and all at once. Ghostty sends 9 wheel events per notch (LinearMouse's 3 lines times
    -- Ghostty's discrete multiplier of 3), and Claude's acceleration grew each event from 1
    -- row up to 6, so a quick spin jumped 54 rows a notch, like Page Up. With acceleration
    -- off (see the command above) one event is one row. Queue the rows here and hand them
    -- over a few per frame, so the view glides. In Normal mode (reading a <C-u> print) the
    -- wheel glides the same way, with <C-y>/<C-e> instead of nvim's 3 lines per event.
    local ROWS_PER_EVENT = 1 -- 9 rows a notch
    local glides = {} -- buf -> { rows = rows still to go (+ is up), mode = "t" | "n", x, y }
    local sent_dir = {} -- job -> direction of the last wheel event sent to Claude
    local glide_timer = vim.uv.new_timer()

    local function glide_step()
      local busy = false
      for buf, g in pairs(glides) do
        local whole = g.rows > 0 and math.floor(g.rows) or math.ceil(g.rows)
        local win = vim.fn.bufwinid(buf)
        local job = vim.api.nvim_buf_is_valid(buf) and vim.b[buf].terminal_job_id
        if not job or win == -1 or vim.api.nvim_get_current_buf() ~= buf or vim.fn.mode() ~= g.mode then
          glides[buf] = nil -- switched views or windows mid-glide: drop the rest
        elseif whole ~= 0 then
          -- More rows per frame when far behind: a fast spin keeps up, each glide eases out.
          local dir = whole > 0 and 1 or -1
          local n = math.max(1, math.floor(math.abs(whole) / 4))
          g.rows = g.rows - dir * n
          if g.mode == "t" then
            -- Claude drops the first wheel event after a change of direction.
            local count = n + ((sent_dir[job] or dir) ~= dir and 1 or 0)
            sent_dir[job] = dir
            local event = ("\27[<%d;%d;%dM"):format(dir > 0 and 64 or 65, g.x, g.y)
            pcall(vim.api.nvim_chan_send, job, event:rep(count))
          else
            vim.api.nvim_win_call(win, function()
              vim.cmd(("normal! %d%s"):format(n, dir > 0 and "\25" or "\5"))
            end)
          end
          busy = true
        end
      end
      if not busy then
        glide_timer:stop()
      end
    end

    glide = function(buf, mode, rows, x, y)
      local g = glides[buf]
      if not g or g.mode ~= mode or g.rows * rows < 0 then
        g = { rows = 0, mode = mode } -- a new glide, or reversed: stop and go the other way
        glides[buf] = g
      end
      g.rows, g.x, g.y = g.rows + rows, x, y
      if not glide_timer:is_active() then
        glide_timer:start(0, 16, vim.schedule_wrap(glide_step))
      end
    end

    local function wheel(buf, key, dir)
      local m = vim.fn.getmousepos()
      local info = m.winid ~= 0 and vim.fn.getwininfo(m.winid)[1]
      if not info or info.bufnr ~= buf or m.winrow > info.height or m.wincol <= info.textoff then
        return key -- over another window or the statusline: the usual scroll
      end
      glide(buf, vim.fn.mode(), dir * ROWS_PER_EVENT, m.wincol - info.textoff, m.winrow)
      return ""
    end

    local function attach(buf)
      -- Only fullscreen Claude has a transcript to print and reads wheel events; any other
      -- program would get all of that typed.
      local job = vim.b[buf].terminal_job_id
      local argv = job and vim.api.nvim_get_chan_info(job).argv or {}
      if not is_claude(buf) or not table.concat(argv, " "):find('"tui":"fullscreen"', 1, true) then
        return
      end
      map_reading(buf)
      focus.attach(buf)
      for key, dir in pairs({ ["<ScrollWheelUp>"] = 1, ["<ScrollWheelDown>"] = -1 }) do
        vim.keymap.set({ "t", "n" }, key, function()
          return wheel(buf, key, dir)
        end, { buffer = buf, expr = true, desc = "Smooth-scroll the Claude panel" })
      end
    end
    vim.api.nvim_create_autocmd("TermOpen", {
      group = group,
      callback = function(ev) attach(ev.buf) end,
    })
    vim.tbl_map(attach, vim.api.nvim_list_bufs()) -- panels already open, when loaded again
  end,
}
