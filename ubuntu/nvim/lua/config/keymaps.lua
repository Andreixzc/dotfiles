-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Check if running in VSCode
local in_vscode = vim.g.vscode ~= nil

-- Common keymaps for both VSCode and regular Neovim
-- Delete without copying to register (like your vanilla vim setup)
vim.keymap.set("n", "d", '"_d', { noremap = true, silent = true, desc = "Delete without yanking" })
vim.keymap.set("v", "d", '"_d', { noremap = true, silent = true, desc = "Delete without yanking" })
vim.keymap.set("n", "dd", '"_dd', { noremap = true, silent = true, desc = "Delete line without yanking" })
vim.keymap.set("n", "D", '"_D', { noremap = true, silent = true, desc = "Delete to end of line without yanking" })
vim.keymap.set("n", "x", '"_x', { noremap = true, silent = true, desc = "Delete character without yanking" })
vim.keymap.set("n", "X", '"_X', { noremap = true, silent = true, desc = "Delete character backward without yanking" })

-- Keep leader+d for explicit delete without yanking (as backup)
vim.keymap.set("n", "<leader>d", '"_d', { noremap = true, silent = true, desc = "Delete without yanking (explicit)" })
vim.keymap.set("v", "<leader>d", '"_d', { noremap = true, silent = true, desc = "Delete without yanking (explicit)" })

-- If you want to explicitly yank and delete, use leader+x
vim.keymap.set("n", "<leader>x", "d", { noremap = true, silent = true, desc = "Cut (delete and yank)" })
vim.keymap.set("v", "<leader>x", "d", { noremap = true, silent = true, desc = "Cut (delete and yank)" })

-- Environment-specific keymaps
if not in_vscode then
  -- ============= REGULAR NEOVIM KEYMAPS =============

  -- Ctrl+C/V style clipboard operations
  vim.keymap.set("v", "<C-c>", '"+y', { noremap = true, silent = true, desc = "Copy selection to clipboard" })
  vim.keymap.set("n", "<C-c>", '"+yy', { noremap = true, silent = true, desc = "Copy line to clipboard" })
  vim.keymap.set("n", "<C-v>", '"+p', { noremap = true, silent = true, desc = "Paste from clipboard" })
  vim.keymap.set("v", "<C-v>", '"+p', { noremap = true, silent = true, desc = "Paste from clipboard" })
  vim.keymap.set(
    "i",
    "<C-v>",
    "<C-r>+",
    { noremap = true, silent = true, desc = "Paste from clipboard in insert mode" }
  )
  vim.keymap.set("v", "<C-x>", '"+x', { noremap = true, silent = true, desc = "Cut to clipboard" })
  vim.keymap.set("n", "<C-x>", '"+dd', { noremap = true, silent = true, desc = "Cut line to clipboard" })

  -- Ctrl+A: Select all and copy
  vim.keymap.set("n", "<C-a>", ":%y+<CR>", { noremap = true, silent = true, desc = "Copy all to clipboard" })

  -- Custom formatting with F3
  vim.keymap.set("n", "<F3>", function()
    require("conform").format({ async = true, lsp_fallback = true })
  end, { noremap = true, silent = true, desc = "Format buffer" })

  -- Alternative: leader+ya for copy all
  vim.keymap.set("n", "<leader>ya", ":%y+<CR>", { noremap = true, silent = true, desc = "Copy all to clipboard" })

  -- Terminal on Ctrl + the key right of "." ("fn ;" on the MacBook, Ctrl+; on the externals).
  -- LazyVim puts it on <C-/>, but Brazilian ABNT2 types ";" on that key, so nvim gets <C-;>.
  -- It broke on the MacBook on 2026-12-03, when it switched from ABC (where the key types "/").
  vim.keymap.set({ "n", "t" }, "<C-;>", function()
    Snacks.terminal.focus(nil, { cwd = LazyVim.root() })
  end, { desc = "Terminal (Root Dir)" })

  -- TELESCOPE KEYMAPS (only in regular Neovim)
  vim.keymap.set("n", "<leader>/", function()
    require("telescope.builtin").live_grep()
  end, { desc = "Live Grep", noremap = true, silent = true })

  -- Same grep on Space + the key right of "." (printed "/" on the MacBook). Since the
  -- MacBook switched to Brazilian ABNT2 on 2026-12-03 that key types ";", so <leader>/
  -- stopped working from it. Right Option tapped alone also types "/" (Karabiner).
  vim.keymap.set("n", "<leader>;", function()
    require("telescope.builtin").live_grep()
  end, { desc = "Live Grep", noremap = true, silent = true })

  vim.keymap.set("n", "<leader><leader>", function()
    require("telescope.builtin").find_files()
  end, { desc = "Find Files", noremap = true, silent = true })

  -- :bd closes every window showing the buffer, so with the Claude panel open the code
  -- window disappears and Claude fills the screen. Route :bd / :bdelete through
  -- Snacks.bufdelete (same as <leader>bd), which swaps in another buffer and keeps the
  -- layout. Unlisted buffers (the Claude terminal itself) still go to the real :bdelete.
  vim.api.nvim_create_user_command("Bdelete", function(opts)
    local buf = opts.args == "" and vim.api.nvim_get_current_buf() or tonumber(opts.args) or vim.fn.bufnr(opts.args)
    if vim.fn.buflisted(buf) == 1 then
      Snacks.bufdelete({ buf = buf, force = opts.bang })
    else
      vim.cmd.bdelete({ args = opts.fargs, bang = opts.bang })
    end
  end, { bang = true, nargs = "?", complete = "buffer", desc = "Delete buffer, keep window layout" })
  vim.cmd([[cnoreabbrev <expr> bd getcmdtype() == ':' && getcmdline() ==# 'bd' ? 'Bdelete' : 'bd']])
  vim.cmd([[cnoreabbrev <expr> bdelete getcmdtype() == ':' && getcmdline() ==# 'bdelete' ? 'Bdelete' : 'bdelete']])

  -- :q has the same problem: in the last code window it leaves Claude filling the screen.
  -- There, close the file instead (Bdelete), and quit Neovim once no file is left.
  -- Everywhere else :q is untouched: a code split, the Claude panel itself, or no panel open.
  vim.api.nvim_create_user_command("Quit", function(opts)
    local cur = vim.api.nvim_get_current_win()
    local function is_code(win)
      return vim.api.nvim_win_get_config(win).relative == "" and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ""
    end
    local wins = vim.tbl_filter(function(win)
      return vim.api.nvim_win_get_config(win).relative == ""
    end, vim.api.nvim_tabpage_list_wins(0))
    local code_wins = vim.tbl_filter(is_code, wins)
    if not is_code(cur) or #code_wins > 1 or #wins == 1 then
      vim.cmd.quit({ bang = opts.bang })
    elseif vim.api.nvim_buf_get_name(0) == "" and #vim.fn.getbufinfo({ buflisted = 1 }) <= 1 then
      vim.cmd.qall({ bang = opts.bang })
    else
      vim.cmd.Bdelete({ bang = opts.bang })
    end
  end, { bang = true, desc = "Quit, but keep the code window next to the Claude panel" })
  vim.cmd([[cnoreabbrev <expr> q getcmdtype() == ':' && getcmdline() ==# 'q' ? 'Quit' : 'q']])
  vim.cmd([[cnoreabbrev <expr> quit getcmdtype() == ':' && getcmdline() ==# 'quit' ? 'Quit' : 'quit']])
else
  -- ============= VSCODE KEYMAPS =============

  -- Use VSCode's native format command
  vim.keymap.set("n", "<leader>f", function()
    vim.fn.VSCodeNotify("editor.action.formatDocument")
  end, { noremap = true, silent = true, desc = "Format document" })

  -- VSCode search functionality (replaces telescope)
  -- Quick Search = telescope-style popup: type, Ctrl+j/k to pick, Enter jumps there, Esc back to code
  -- (full search sidebar is still on <leader>fg)
  vim.keymap.set("n", "<leader>/", function()
    vim.fn.VSCodeNotify("workbench.action.quickTextSearch")
  end, { desc = "VSCode: Quick Search", noremap = true, silent = true })

  vim.keymap.set("n", "<leader><leader>", function()
    vim.fn.VSCodeNotify("workbench.action.quickOpen")
  end, { desc = "VSCode: Quick Open", noremap = true, silent = true })

  -- Additional VSCode search keymaps for consistency
  vim.keymap.set("n", "<leader>ff", function()
    vim.fn.VSCodeNotify("workbench.action.quickOpen")
  end, { desc = "VSCode: Quick Open", noremap = true, silent = true })

  vim.keymap.set("n", "<leader>fg", function()
    vim.fn.VSCodeNotify("workbench.action.findInFiles")
  end, { desc = "VSCode: Find in Files", noremap = true, silent = true })

  -- Show/hide the file explorer like LazyVim's <leader>e
  -- (hiding it from inside the explorer is a "space e" binding in VS Code's keybindings.json)
  vim.keymap.set("n", "<leader>e", function()
    vim.fn.VSCodeNotify("workbench.action.toggleSidebarVisibility")
  end, { desc = "VSCode: Toggle Explorer", noremap = true, silent = true })
end

-- ============= COMMON KEYMAPS (both environments) =============

-- Copy/paste with leader key (always available as backup)
vim.keymap.set("n", "<leader>y", '"+y', { noremap = true, silent = true, desc = "Copy to clipboard" })
vim.keymap.set("v", "<leader>y", '"+y', { noremap = true, silent = true, desc = "Copy selection to clipboard" })
vim.keymap.set("n", "<leader>p", '"+p', { noremap = true, silent = true, desc = "Paste from clipboard" })
vim.keymap.set("v", "<leader>p", '"+p', { noremap = true, silent = true, desc = "Paste from clipboard" })

-- Paste without yanking the replaced text (very useful!)
vim.keymap.set(
  "v",
  "<leader>P",
  '"_dP',
  { noremap = true, silent = true, desc = "Paste without yanking replaced text" }
)

-- Better Terminal Scrolling (Fix for "buggy" feeling)
-- logic: Switch to Normal (Reading) Mode so the view doesn't snap back to the bottom
-- (in the Claude panel, <C-u>/<C-b> first print the conversation, see claudeClode.lua)
vim.keymap.set("t", "<C-u>", [[<C-\><C-n><C-u>]], { desc = "Scroll Up" })
vim.keymap.set("t", "<C-d>", [[<C-\><C-n><C-d>]], { desc = "Scroll Down" })
vim.keymap.set("t", "<C-b>", [[<C-\><C-n><C-b>]], { desc = "Page Up" })
vim.keymap.set("t", "<C-f>", [[<C-\><C-n><C-f>]], { desc = "Page Down" })

-- Resize splits live: Ctrl+Shift+h/l pushes the vertical border left/right (hold to repeat)
-- Works from the code window and from inside the Claude/terminal panel
local function push_border(dir)
  local has_right = vim.fn.winnr("l") ~= vim.fn.winnr()
  local grow = (dir == "l") == has_right
  vim.cmd("vertical resize " .. (grow and "+5" or "-5"))
end
vim.keymap.set({ "n", "t" }, "<C-S-h>", function() push_border("h") end, { desc = "Move split border left" })
vim.keymap.set({ "n", "t" }, "<C-S-l>", function() push_border("l") end, { desc = "Move split border right" })

-- Standard Claude Code Toggle
vim.keymap.set({ "n", "t" }, "<C-,>", "<cmd>ClaudeCode<CR>", { desc = "Toggle Claude Code", noremap = true, silent = true })

-- Alternative Toggle: Space+c+c (Since Ctrl+, is unreliable in some terminals like Ghostty)
-- Normal mode only: in terminal mode <Space> would stall every space typed into Claude
vim.keymap.set("n", "<leader>cc", "<cmd>ClaudeCode<CR>", { desc = "Toggle Claude Code", noremap = true, silent = true })
