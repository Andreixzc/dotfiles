-- Check if running in VSCode
local in_vscode = vim.g.vscode ~= nil

-- Common options for both VSCode and regular Neovim
vim.opt.relativenumber = false

if in_vscode then
  -- Let VS Code handle all syntax highlighting natively.
  -- Without this, Neovim's legacy :syntax engine overrides VS Code's
  -- TextMate grammars and semantic tokens from language servers.
  vim.cmd("syntax off")
else
  -- Options only for regular Neovim (not VSCode)
  vim.opt.colorcolumn = "80" -- Show ruler at 80 characters
  -- REMOVED: vim.g.python_black_args = { "--line-length", "79" }
  -- REMOVED: vim.g.python_flake8_args = { "--max-line-length", "79" }
  -- Now tools will read project-specific configs like .flake8, pyproject.toml, etc.
end
