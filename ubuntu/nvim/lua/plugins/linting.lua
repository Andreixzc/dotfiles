-- Only configure linters in regular Neovim
-- VSCode handles linting through extensions
local project = require("config.python_project")

return vim.g.vscode and {} or {
  "mfussenegger/nvim-lint",
  opts = function(_, opts)
    -- Only one of these runs per file, see config/python_project.lua:
    -- flake8 where the project has a flake8 config, ruff everywhere else
    opts.linters_by_ft.python = { "flake8", "ruff", "ruff_basic" }

    -- No markdownlint (from LazyVim's markdown extra): its warnings are style
    -- nags like MD013/line-length
    opts.linters_by_ft.markdown = {}

    opts.linters.flake8 = {
      condition = function(ctx)
        return project.linter(ctx.filename).name == "flake8"
      end,
      -- flake8 looks for its config from Neovim's cwd, not the file, so
      -- point it at the project's config explicitly
      prepend_args = {
        "--config",
        function()
          return project.linter(0).config
        end,
      },
    }

    -- Projects whose ruff config picks its own rules
    opts.linters.ruff = {
      condition = function(ctx)
        local linter = project.linter(ctx.filename)
        return linter.name == "ruff" and linter.select ~= nil
      end,
    }

    -- No config, or a ruff config that doesn't pick rules: ruff >= 0.16 turns
    -- on ~400 rules by default, so pin the classic set (syntax errors, unused
    -- imports, undefined names...) that older ruff used and projects pin
    local ruff = require("lint.linters.ruff")
    local args = vim.deepcopy(ruff.args)
    table.insert(args, 2, "--select") -- right after the `check` subcommand
    table.insert(args, 3, "E4,E7,E9,F")
    opts.linters.ruff_basic = vim.tbl_extend("force", ruff, {
      args = args,
      condition = function(ctx)
        local linter = project.linter(ctx.filename)
        return linter.name == "ruff" and linter.select == nil
      end,
    })
  end,
}
