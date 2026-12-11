-- =====================
-- Seu init.lua normal
-- =====================

-- Exemplo de opções básicas
vim.opt.swapfile = false

-- `nvim .` (or any single folder): start in that folder on the dashboard instead
-- of opening the file explorer on it. <leader>e still opens the explorer.
if not vim.g.vscode and vim.fn.argc() == 1 and vim.fn.isdirectory(vim.fn.argv(0)) == 1 then
  local dir = vim.fn.argv(0)
  vim.cmd("%argdelete")
  vim.cmd.cd(vim.fn.fnameescape(dir))
  -- nvim already made a buffer for the folder before this file ran; drop it
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.fn.isdirectory(vim.api.nvim_buf_get_name(buf)) == 1 then
      vim.api.nvim_buf_set_name(buf, "")
    end
  end
end

-- Bootstrap lazy.nvim, LazyVim e seus plugins
require("config.lazy")

vim.opt.foldmethod = "expr"
vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
vim.opt.foldenable = false
vim.opt.foldlevel = 99

-- Força recalcular folds quando abrir arquivo
vim.api.nvim_create_autocmd("BufReadPost", {
  pattern = "*",
  callback = function()
    vim.cmd("normal! zx")
  end,
})

-- =====================
-- BLOQUEIO NUCLEAR SPELL (apenas no VSCode Neovim)
-- =====================

if vim.g.vscode then
  local vscode = require('vscode-neovim')
  vim.keymap.set('n', 'zM', function() vscode.action('editor.foldAll') end)
  vim.keymap.set('n', 'zR', function() vscode.action('editor.unfoldAll') end)
  vim.keymap.set('n', 'zc', function() vscode.action('editor.fold') end)
  vim.keymap.set('n', 'zC', function() vscode.action('editor.foldRecursively') end)
  vim.keymap.set('n', 'zo', function() vscode.action('editor.unfold') end)
  vim.keymap.set('n', 'zO', function() vscode.action('editor.unfoldRecursively') end)
  vim.keymap.set('n', 'za', function() vscode.action('editor.toggleFold') end)

  -- Use VSCode's native movements to seamlessly skip folds when no count is provided
  vim.keymap.set('n', 'j', 'v:count == 0 ? \'<Cmd>call VSCodeNotify("cursorDown")<CR>\' : \'j\'', { expr = true, silent = true })
  vim.keymap.set('n', 'k', 'v:count == 0 ? \'<Cmd>call VSCodeNotify("cursorUp")<CR>\' : \'k\'', { expr = true, silent = true })
  vim.keymap.set('x', 'j', 'v:count == 0 ? \'<Cmd>call VSCodeNotify("cursorDownSelect")<CR>\' : \'j\'', { expr = true, silent = true })
  vim.keymap.set('x', 'k', 'v:count == 0 ? \'<Cmd>call VSCodeNotify("cursorUpSelect")<CR>\' : \'k\'', { expr = true, silent = true })

  -- Desliga spell globalmente
  vim.opt.spell = false

  -- Garante que qualquer buffer novo também fique sem spell
  vim.api.nvim_create_autocmd({ "BufEnter", "FileType" }, {
    pattern = "*",
    callback = function()
      vim.opt_local.spell = false
    end,
  })

  -- Segurança extra: se algum plugin tentar ativar depois,
  -- roda no VimEnter também
  vim.api.nvim_create_autocmd("VimEnter", {
    callback = function()
      vim.opt.spell = false
    end,
  })
end

vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile", "BufEnter" }, {
  pattern = "*",
  callback = function()
    -- 1. Pega o diretório do arquivo atual
    local current_file = vim.api.nvim_buf_get_name(0)
    if current_file == "" then return end
    local current_dir = vim.fs.dirname(current_file)

    -- 2. Procura por .nolint subindo a árvore de diretórios
    local markers = vim.fs.find({ ".nolint" }, {
      path = current_dir,
      upward = true,
      stop = vim.uv.cwd()
    })

    -- 3. Se encontrar, desliga o diagnóstico (mensagens de erro)
    if #markers > 0 then
      -- Desabilita diagnósticos (o sublinhado e texto de erro)
      -- vim.diagnostic.disable() was removed in Neovim 0.12; enable(false) exists since 0.10
      vim.diagnostic.enable(false, { bufnr = 0 })
      -- Opcional: Desliga o LSP completamente para este buffer (economiza RAM)
      -- (só os clientes anexados; detach de um cliente não anexado gera aviso)
      for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
        vim.lsp.buf_detach_client(0, client.id)
      end
    end
  end,
})
