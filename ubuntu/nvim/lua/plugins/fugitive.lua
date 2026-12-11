return {
  "tpope/vim-fugitive",
  cmd = {
    "G",
    "Git",
    "Gdiffsplit",
    "Gvdiffsplit",
    "Gdiff",
    "Gvdiff",
    "Gread",
    "Gwrite",
    "Gedit",
    "Gblame",
    "GBrowse",
  },
  config = function()
    -- Old fugitive command names (removed upstream) kept as aliases for muscle memory
    vim.api.nvim_create_user_command("Gvdiff", function(o)
      vim.cmd("Gvdiffsplit " .. o.args)
    end, { nargs = "*", desc = "fugitive: vertical diff against index/rev" })

    vim.api.nvim_create_user_command("Gdiff", function(o)
      vim.cmd("Gdiffsplit " .. o.args)
    end, { nargs = "*", desc = "fugitive: diff against index/rev" })

    vim.api.nvim_create_user_command("Gblame", function()
      vim.cmd("Git blame")
    end, { desc = "fugitive: blame current file" })
  end,
}
