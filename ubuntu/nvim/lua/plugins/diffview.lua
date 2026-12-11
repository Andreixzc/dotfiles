-- Side-by-side review of every changed file (e.g. what Claude just did)
-- Tab/S-Tab next/prev file, ]c/[c next/prev change, - stage/unstage file
-- <leader>go toggles "only changes" (collapse unchanged lines) in the diff panes
-- New and deleted files open as a single pane instead of next to an empty one

-- false: treesitter folds, all open (za/zc work on code)
-- true: diff folds, unchanged lines collapsed so only the changes + context show
local changes_only = false

local function set_folds(winid)
  if changes_only then
    vim.wo[winid].foldmethod = "diff"
    vim.wo[winid].foldlevel = 0
  else
    vim.wo[winid].foldmethod = "expr"
    vim.wo[winid].foldexpr = "v:lua.vim.treesitter.foldexpr()"
    vim.wo[winid].foldlevel = 99
  end
  vim.wo[winid].foldenable = true
end

local function toggle_changes_only()
  changes_only = not changes_only
  for _, winid in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.wo[winid].diff then
      set_folds(winid)
    end
  end
  vim.notify(changes_only and "Diffview: only changes" or "Diffview: full file")
end

-- Diffview opens every file at line 1, so on big files the change can be far off-screen
local function goto_first_change()
  local view = require("diffview.lib").get_current_view()
  local win = view and view.cur_layout and view.cur_layout:get_main_win()
  if not (win and vim.api.nvim_win_is_valid(win.id)) then
    return
  end
  vim.api.nvim_win_call(win.id, function()
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    -- ]c skips a change under the cursor, so only use it when line 1 is unchanged
    if vim.fn.diff_hlID(1, 1) == 0 and vim.fn.diff_filler(1) == 0 then
      vim.cmd("silent! normal! ]c")
    end
    vim.cmd("normal! zz")
  end)
end

-- A new or deleted file has nothing on one side, so the 2-pane diff is just the file next to an
-- empty pane. Diffview picks each file's layout when it builds the file list, so give those files
-- its built-in single-window layout (diff1_plain), showing the side that has content.
local function single_pane_for_new_and_deleted_files()
  local FileEntry = require("diffview.scene.file_entry").FileEntry
  local Diff1 = require("diffview.scene.layouts.diff_1").Diff1
  local Diff2 = require("diffview.scene.layouts.diff_2").Diff2

  local with_layout = FileEntry.with_layout
  FileEntry.with_layout = function(layout_class, opt)
    local entry = with_layout(layout_class, opt)
    -- opt.commit is only set by file history, which keeps 2 panes (its "open in diffview"
    -- action reads the left pane)
    if opt.commit or not entry.layout:instanceof(Diff2) then
      return entry
    end

    local left, right = entry.layout.a.file, entry.layout.b.file
    local keep
    if left.nulled and not right.nulled then
      keep = right -- new file
    elseif opt.status == "D" and not left.nulled then
      -- deleted file (checked by status: between two commits diffview doesn't flag the empty side)
      keep = left
    end

    if keep then
      entry.two_pane_layout = entry.layout
      entry.layout = Diff1({ b = keep })
    end
    return entry
  end

  -- g<C-x> (cycle layout) builds the 2-pane layout from the file's current one, so hand it the
  -- original two panes (otherwise a deleted file would show its old content on both sides)
  local convert_layout = FileEntry.convert_layout
  FileEntry.convert_layout = function(self, target_layout)
    if self.two_pane_layout then
      self.layout, self.two_pane_layout = self.two_pane_layout, nil
    end
    return convert_layout(self, target_layout)
  end
end

-- Diffview opens in its own tab, so the Claude panel (claude-code.nvim's terminal split) stayed
-- behind in the tab you came from. If it's open there, show the same terminal on the right of
-- diffview's tab too, at the same width. It's one terminal, so it's the same Claude session.
local function show_claude_panel(view)
  local tab = vim.api.nvim_get_current_tabpage()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    if
      vim.api.nvim_win_get_tabpage(win) ~= tab
      and vim.api.nvim_win_get_config(win).relative == ""
      and vim.bo[buf].buftype == "terminal"
      and vim.api.nvim_buf_get_name(buf):find("claude")
    then
      -- Without entering it, and with autocmds off: the panel's focus autocmds would otherwise
      -- start insert mode in the diff window
      local panel = vim.api.nvim_open_win(buf, false, {
        split = "right",
        win = -1,
        width = vim.api.nvim_win_get_width(win),
        noautocmd = true,
      })
      vim.wo[panel].winfixbuf = true -- pinned to Claude, like the original (autocmds.lua)
      vim.wo[panel].winfixwidth = true -- keeps its width when diffview rearranges its windows

      -- Under ~110 columns diffview's temporary splits still take columns from the panel while
      -- it switches files, so give them back afterwards. Both windows show one terminal, so
      -- they should stay the same width.
      local width
      view.emitter:on("file_open_pre", function()
        width = vim.api.nvim_win_is_valid(panel) and vim.api.nvim_win_get_width(panel) or nil
      end)
      view.emitter:on("file_open_post", function()
        if width and vim.api.nvim_win_is_valid(panel) then
          vim.api.nvim_win_set_width(panel, width)
        end
      end)
      return
    end
  end
end

return {
  "sindrets/diffview.nvim",
  enabled = not vim.g.vscode,
  cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewFileHistory" },
  opts = {
    hooks = {
      -- Start in the diff (right pane) instead of the file list, so ]c/[c work right away
      view_opened = function(view)
        vim.schedule(function()
          vim.cmd("wincmd b")
          show_claude_panel(view)
        end)
      end,
      -- Diff mode forces foldmethod=diff, which only folds unchanged lines, so za/zc
      -- did nothing on code. Use treesitter folds in both panes instead (all open),
      -- unless "only changes" is toggled on.
      diff_buf_win_enter = function(_, winid)
        set_folds(winid)
      end,
    },
    keymaps = {
      view = {
        { "n", "<leader>go", toggle_changes_only, { desc = "Diffview: toggle only changes" } },
      },
      file_panel = {
        { "n", "<leader>go", toggle_changes_only, { desc = "Diffview: toggle only changes" } },
      },
    },
  },
  config = function(_, opts)
    require("diffview").setup(opts)
    single_pane_for_new_and_deleted_files()
    -- Only the first time each file is shown, so staging/refreshing doesn't move the cursor
    DiffviewGlobal.emitter:on("file_open_new", function()
      vim.schedule(goto_first_change)
    end)
  end,
  keys = {
    {
      "<leader>gv",
      function()
        if next(require("diffview.lib").views) == nil then
          vim.cmd("DiffviewOpen")
        else
          vim.cmd("DiffviewClose")
        end
      end,
      desc = "Diffview: toggle (all changes)",
    },
    { "<leader>gV", "<cmd>DiffviewFileHistory %<cr>", desc = "Diffview: current file history" },
  },
}
