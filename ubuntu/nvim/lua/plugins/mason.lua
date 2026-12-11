-- Ensure Mason and mason-lspconfig are properly loaded
return {
  {
    "mason-org/mason.nvim",
    enabled = not vim.g.vscode,
    opts = {
      ensure_installed = {
        "stylua",
        "shellcheck", 
        "shfmt",
        "flake8",
        "black",
        "isort",
        "ruff",
        "pyright",
      },
    },
  },
  {
    "mason-org/mason-lspconfig.nvim",
    enabled = not vim.g.vscode,
    opts = {
      ensure_installed = {
        "pyright",
      },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = {
        "java",
      },
    },
  },
  -- Java LSP via jdtls
  {
    "mason-org/mason-lspconfig.nvim",
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      vim.list_extend(opts.ensure_installed, { "jdtls" })
    end,
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        jdtls = {},
      },
    },
  },
}
