-- Only configure formatters in regular Neovim
-- VSCode handles formatting through extensions
local project = require("config.python_project")

return vim.g.vscode and {} or {
  "stevearc/conform.nvim",
  init = function()
    -- Only format Python on save when the project declares a formatter,
    -- otherwise saving would reformat whole files in repos that don't use one.
    -- F3 / <leader>cf still format on demand.
    vim.api.nvim_create_autocmd("FileType", {
      pattern = "python",
      callback = function(ev)
        if not project.formatters(ev.buf) then
          vim.b[ev.buf].autoformat = false
        end
      end,
    })
  end,
  opts = {
    formatters_by_ft = {
      -- black/isort or ruff, whichever the project uses (config/python_project.lua)
      python = function(bufnr)
        return project.formatters(bufnr) or { "ruff_format" }
      end,
      cpp = { "clang_format" },
    },
    formatters = {
      black = {
        -- Black reads [tool.black] from pyproject.toml itself; this covers
        -- projects that only set the line length in .pre-commit-config.yaml
        prepend_args = function(_, ctx)
          local length = project.black_line_length(ctx.buf)
          return length and { "--line-length", length } or {}
        end,
      },
      clang_format = {
        command = "clang-format",
      },
    },
  },
}
