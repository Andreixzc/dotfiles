-- Disable Treesitter highlighting in VSCode — it handles syntax highlighting natively.
-- Treesitter is still loaded so fold expressions (foldexpr) continue to work.
return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      if vim.g.vscode then
        opts.highlight = { enable = false }
      end
      return opts
    end,
  },
}
