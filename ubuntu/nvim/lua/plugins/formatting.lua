-- Only configure formatters in regular Neovim
-- VSCode handles formatting through extensions
return vim.g.vscode and {} or {
  "stevearc/conform.nvim",
  opts = {
    formatters_by_ft = {
      python = { "black" },
      cpp = { "clang_format" },
    },
    formatters = {
      black = {
        -- REMOVED: prepend_args = { "--line-length", "79" },
        -- Now Black will read from project's pyproject.toml or use default 88
      },
      clang_format = {
        command = "clang-format",
      },
    },
  },
}
