-- Keep the bufferline tabs still while cycling with [b / ]b.
-- When the tabs don't all fit, bufferline hides tabs from whichever side is
-- longer, which drags the current tab to the middle and shifts the whole strip
-- on every switch. This swaps in page-style scrolling: tabs stay put, and the
-- strip only flips a page when the current tab would otherwise go off-screen.
-- If a bufferline update renames its internal `truncate`, the patch is skipped
-- and the default (centring) behaviour comes back.

local strwidth = vim.api.nvim_strwidth
local first = { id = nil, index = 1 } -- leftmost visible tab from the last draw

local function sticky_truncate(original)
  return function(before, current, after, width, marker, visible)
    local all = vim.list_extend(vim.list_extend(vim.list_extend({}, before.items), current.items), after.items)
    local n = #all
    -- nil when the focused window isn't a listed buffer (Claude panel, explorer)
    local c = current.items[1] and #before.items + 1

    local function marker_size(count, size)
      return count > 0 and strwidth(tostring(count)) + size or 0
    end
    local function fits(s, e)
      local len = marker_size(s - 1, marker.left_element_size) + marker_size(n - e, marker.right_element_size)
      for i = s, e do
        len = len + all[i].length
      end
      return len <= width
    end

    -- Everything fits, or even the current tab alone doesn't: leave it to bufferline
    if n == 0 or fits(1, n) or (c and not fits(c, c)) then
      first.id, first.index = nil, 1
      return original(before, current, after, width, marker, visible)
    end

    -- Start where the strip started last time; if the current tab walked off an
    -- edge, flip a whole page so the strip moves once instead of on every press
    local s = math.min(first.index, n)
    for i, item in ipairs(all) do
      if item.id == first.id then
        s = i
        break
      end
    end
    if c and c < s then
      s = c
      while s > 1 and fits(s - 1, c) do
        s = s - 1
      end
    elseif c and not fits(s, c) then
      s = c
    end
    local e = s
    while e < n and fits(s, e + 1) do
      e = e + 1
    end
    -- Don't leave a gap at the end after closing tabs
    while e == n and s > 1 and fits(s - 1, e) do
      s = s - 1
    end

    first.id, first.index = all[s].id, s
    marker.left_count, marker.right_count = s - 1, n - e
    visible = vim.list_slice(all, s, e)
    local segments = {}
    for i, item in ipairs(visible) do
      segments[i] = item.component(visible[i + 1])
    end
    return segments, marker, visible
  end
end

return {
  "akinsho/bufferline.nvim",
  init = function()
    vim.api.nvim_create_autocmd("User", {
      pattern = "LazyLoad",
      callback = function(ev)
        if ev.data ~= "bufferline.nvim" then
          return
        end
        local tabline = require("bufferline.ui").tabline
        for i = 1, math.huge do
          local name, fn = debug.getupvalue(tabline, i)
          if not name then
            break
          end
          if name == "truncate" then
            debug.setupvalue(tabline, i, sticky_truncate(fn))
            break
          end
        end
        return true
      end,
    })
  end,
}
