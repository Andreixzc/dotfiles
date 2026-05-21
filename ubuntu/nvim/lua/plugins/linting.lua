-- Only configure linters in regular Neovim
-- VSCode handles linting through extensions
return vim.g.vscode and {} or {
  "mfussenegger/nvim-lint",
  opts = {
    linters_by_ft = {
      python = { "flake8" },
    },
  },
}