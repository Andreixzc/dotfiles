-- ~/.config/nvim/lua/plugins/snacks.lua
-- Keep Telescope for searches; use Snacks for vim.ui.select menus.
-- In VSCode: no snacks explorer, so <leader>e only toggles VSCode's sidebar (see keymaps.lua)
return vim.g.vscode and {
  "folke/snacks.nvim",
  opts = { explorer = { enabled = false } },
  keys = {
    { "<leader>e", false },
    { "<leader>E", false },
    { "<leader>fe", false },
    { "<leader>fE", false },
  },
} or {
  "folke/snacks.nvim",
  opts = {
    picker = {
      enabled = false,
      ui_select = true,
      sources = {
        select = { focus = "list" },
      },
    },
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
  config = function(_, opts)
    require("snacks").setup(opts)
    -- Install only the selection UI even though the general picker is disabled.
    -- Agentic uses this for mode, model, and reasoning-effort menus.
    require("snacks.picker").setup()
  end,
  -- Completely remove the conflicting keys
  keys = {
    { "<leader>/", false },
    { "<leader><leader>", false },
  },
  -- Load after telescope
  priority = 900, -- Lower than telescope's 1000
}
