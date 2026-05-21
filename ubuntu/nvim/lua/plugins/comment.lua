-- Only load Comment.nvim in regular Neovim
-- VSCode handles commenting natively
return vim.g.vscode and {} or {
    "numToStr/Comment.nvim",
    config = function()
      require("Comment").setup({
         -- Just enable standard keybindings
         mappings = {
             basic = true,
             extra = false, -- Disables gco, gcO, etc which can be messy
         },
      })
    end,
  }