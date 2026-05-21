-- Add this to the end of your existing autocmds.lua file

-- Check if running in VSCode
local in_vscode = vim.g.vscode ~= nil

if not in_vscode then
  -- FORCE RIPGREP IMMEDIATELY ON STARTUP
  vim.api.nvim_create_autocmd("VimEnter", {
    callback = function()
      -- Override any LazyVim grep settings
      vim.opt.grepprg = "rg --vimgrep --no-heading --smart-case --hidden --glob '!.git/'"
      vim.opt.grepformat = "%f:%l:%c:%m"

      -- Force telescope to use ripgrep if it's loaded
      vim.schedule(function()
        local ok, telescope = pcall(require, "telescope")
        if ok then
          local config = require("telescope.config")
          config.values.vimgrep_arguments = {
            "rg",
            "--color=never",
            "--no-heading",
            "--with-filename",
            "--line-number",
            "--column",
            "--smart-case",
            "--hidden",
            "--glob=!.git/",
          }
          print("🔍 Ripgrep forced for all searches!")
        end
      end)
    end,
  })

  -- DISABLED: Auto-format Python files with Black (only in regular Neovim)
  -- Uncomment the block below if you want to re-enable auto-formatting on save
  --[[
  vim.api.nvim_create_autocmd("BufWritePre", {
    pattern = "*.py",
    callback = function()
      local filepath = vim.fn.expand("%:p")
      -- Garante que o arquivo seja formatado corretamente
      vim.cmd("silent! write") -- salva antes de rodar
      local result = vim.fn.system({ "/home/andrei/work/venvs/gv3/bin/black", "--line-length", "79", filepath })

      -- Verifica se o comando foi executado corretamente
      if vim.v.shell_error ~= 0 then
        print("Erro Ao formatar")
        print(result) -- exibe a saída do Black para ver o erro
      else
        print("Arq formatado") -- mostra a confirmação
      end

      -- Recarrega o arquivo formatado
      vim.cmd("edit!")
    end,
  })
  --]]

  -- Template cpp (only in regular Neovim)
  vim.api.nvim_create_autocmd("BufNewFile", {
    pattern = "*.cpp",
    command = "0r ~/.template.cpp",
  })
end
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "txt" },
  callback = function()
    vim.opt_local.spell = false
  end,
})

-- NOTE: Keymaps have been moved to keymaps.lua for better organization
-- All Ctrl+A, Ctrl+_, and search keymaps are now handled there
