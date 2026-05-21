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

  -- TELESCOPE KEYMAPS (only in regular Neovim)
  vim.keymap.set("n", "<leader>/", function()
    require("telescope.builtin").live_grep()
  end, { desc = "Live Grep", noremap = true, silent = true })

  vim.keymap.set("n", "<leader><leader>", function()
    require("telescope.builtin").find_files()
  end, { desc = "Find Files", noremap = true, silent = true })
else
  -- ============= VSCODE KEYMAPS =============

  -- Use VSCode's native format command
  vim.keymap.set("n", "<leader>f", function()
    vim.fn.VSCodeNotify("editor.action.formatDocument")
  end, { noremap = true, silent = true, desc = "Format document" })

  -- VSCode search functionality (replaces telescope)
  vim.keymap.set("n", "<leader>/", function()
    vim.fn.VSCodeNotify("workbench.action.findInFiles")
  end, { desc = "VSCode: Find in Files", noremap = true, silent = true })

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
vim.keymap.set("t", "<C-u>", [[<C-\><C-n><C-u>]], { desc = "Scroll Up" })
vim.keymap.set("t", "<C-d>", [[<C-\><C-n><C-d>]], { desc = "Scroll Down" })
vim.keymap.set("t", "<C-b>", [[<C-\><C-n><C-b>]], { desc = "Page Up" })
vim.keymap.set("t", "<C-f>", [[<C-\><C-n><C-f>]], { desc = "Page Down" })

-- Standard Claude Code Toggle
vim.keymap.set({ "n", "t" }, "<C-,>", "<cmd>ClaudeCode<CR>", { desc = "Toggle Claude Code", noremap = true, silent = true })

-- Alternative Toggle: Space+c+c (Since Ctrl+, is unreliable in some terminals like Ghostty)
vim.keymap.set({ "n", "t" }, "<leader>cc", "<cmd>ClaudeCode<CR>", { desc = "Toggle Claude Code", noremap = true, silent = true })
