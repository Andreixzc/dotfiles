-- ~/.config/nvim/lua/plugins/snacks.lua
-- Completely disable snacks picker to avoid conflicts
return vim.g.vscode and {} or {
  "folke/snacks.nvim",
  opts = {
    picker = { enabled = false }, -- Completely disable picker
    explorer = {
      enabled = true, -- Enable explorer
      replace_netrw = true,
    },
    styles = {
      explorer = {
        position = "left", -- Force explorer to the left
        width = 30,
      },
    },
  },
  -- Completely remove the conflicting keys
  keys = {
    { "<leader>/", false },
    { "<leader><leader>", false },
  },
  -- Load after telescope
  priority = 900, -- Lower than telescope's 1000
}
