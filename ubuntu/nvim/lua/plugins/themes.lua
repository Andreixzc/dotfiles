-- Theme switching: <leader>th opens a picker with live preview (or run
-- :colorscheme <name>). Whatever you pick is remembered across restarts.
-- To add a theme, add one line below with lazy = true: it only loads when picked.
if vim.g.vscode then
  return {}
end

local state_file = vim.fn.stdpath("state") .. "/colorscheme"

return {
  { "rebelot/kanagawa.nvim", lazy = true },
  { "rose-pine/neovim", name = "rose-pine", lazy = true },
  { "ellisonleao/gruvbox.nvim", lazy = true },
  { "navarasu/onedark.nvim", lazy = true },
  { "EdenEast/nightfox.nvim", lazy = true },
  { "neanias/everforest-nvim", lazy = true },

  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = function()
        local ok, lines = pcall(vim.fn.readfile, state_file)
        local saved = ok and lines[1] or "vscode"
        if not pcall(vim.cmd.colorscheme, saved) then
          vim.cmd.colorscheme("vscode")
        end
        vim.api.nvim_create_autocmd("ColorScheme", {
          callback = function(ev)
            pcall(vim.fn.writefile, { ev.match }, state_file)
          end,
        })
      end,
    },
  },

  {
    "nvim-telescope/telescope.nvim",
    keys = {
      {
        "<leader>th",
        function()
          -- Lazy-loaded themes aren't on the runtimepath yet; load them so the picker lists them
          local themes = {}
          for name, plugin in pairs(require("lazy.core.config").plugins) do
            if not plugin._.loaded and vim.uv.fs_stat(plugin.dir .. "/colors") then
              themes[#themes + 1] = name
            end
          end
          require("lazy").load({ plugins = themes })
          require("telescope.builtin").colorscheme({ enable_preview = true, ignore_builtins = true })
        end,
        desc = "Switch Theme",
      },
    },
  },
}
