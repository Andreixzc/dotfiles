-- Fewer popups while typing (regular Neovim only)
return vim.g.vscode and {} or {
  {
    "saghen/blink.cmp",
    opts = {
      completion = {
        -- Docs window next to the completion menu: <C-space> to show it
        documentation = { auto_show = false },
      },
    },
  },
  {
    "folke/noice.nvim",
    opts = {
      lsp = {
        -- Function signature box when typing "(": <C-k> in insert mode to show it
        signature = { auto_open = { enabled = false } },
        -- "✔ pyright" progress box in the corner: pyright re-analyzes on
        -- nearly every keystroke, so it flashed constantly
        progress = { enabled = false },
      },
    },
  },
}
