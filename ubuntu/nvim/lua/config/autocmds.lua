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
      local result = vim.fn.system({ vim.fn.exepath("black"), "--line-length", "79", filepath })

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
    command = "silent 0r ~/.template.cpp",
  })

  -- Template python (only in regular Neovim)
  vim.api.nvim_create_autocmd("BufNewFile", {
    pattern = "*.py",
    command = "silent 0r ~/.template.py",
  })
end
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "txt" },
  callback = function()
    vim.opt_local.spell = false
  end,
})

-- Keep the Claude Code terminal out of the buffer list, so it lives only in its
-- sidebar split and never shows up as a bufferline tab. Otherwise [b / ]b cycle
-- into it, it takes over the code window, and you're stuck in terminal mode
-- where [b just gets typed into Claude.
-- BufFilePost: claude-code.nvim renames the buffer to "claude-code" right after
-- :terminal starts. TermOpen: covers the float path and a plain `:term claude`.
-- Also keep the maximum scrollback, so long sessions can be read from the start.
-- And pin the panel with 'winfixbuf': in Normal mode inside it, H/L, ]b or opening
-- a file from a picker would otherwise load a code buffer over Claude.
-- BufWinEnter: the toggle shows the existing buffer in a fresh split each time.
vim.api.nvim_create_autocmd({ "TermOpen", "BufFilePost", "BufWinEnter" }, {
  callback = function(ev)
    if vim.bo[ev.buf].buftype == "terminal" and vim.api.nvim_buf_get_name(ev.buf):find("claude") then
      vim.bo[ev.buf].buflisted = false
      vim.bo[ev.buf].scrollback = 100000
      for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do
        vim.wo[win].winfixbuf = true
      end
    end
  end,
})

-- NOTE: Keymaps have been moved to keymaps.lua for better organization
-- All Ctrl+A, Ctrl+_, and search keymaps are now handled there

-- gf / gF on a path in the Claude panel (or the Agentic chat) opens it in the code
-- window, at the line for "file:12", and keeps the panel and its reading position.
-- Plain gf can't work there: 'winfixbuf' pins the panel to Claude.
local function claude_gf()
  local cfile = vim.fn.expand("<cfile>")
  if cfile == "" then
    return
  end
  local line = vim.fn.getline(".")
  local lnum = line:match(vim.pesc(cfile) .. ":(%d+)")
  local path = vim.fn.findfile(cfile, ".;") ~= "" and vim.fn.findfile(cfile, ".;") or cfile
  if vim.fn.filereadable(path) == 0 then
    return vim.notify("No file: " .. cfile, vim.log.levels.WARN)
  end
  -- The last window you were in, unless it's another panel; else the first code window.
  local target = vim.fn.win_getid(vim.fn.winnr("#"))
  local function usable(win)
    local b = vim.api.nvim_win_get_buf(win)
    return win ~= 0 and win ~= vim.api.nvim_get_current_win() and vim.bo[b].buftype == ""
      and not vim.wo[win].winfixbuf and vim.api.nvim_win_get_config(win).relative == ""
  end
  if not usable(target) then
    target = nil
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if usable(win) then
        target = win
        break
      end
    end
  end
  if target then
    vim.api.nvim_set_current_win(target)
  else
    vim.cmd("topleft vsplit")
  end
  vim.cmd.edit(vim.fn.fnameescape(path))
  if lnum then
    pcall(vim.api.nvim_win_set_cursor, 0, { tonumber(lnum), 0 })
    vim.cmd("normal! zz")
  end
end

local function is_claude_panel(buf)
  return (vim.bo[buf].buftype == "terminal" and vim.api.nvim_buf_get_name(buf):find("claude") ~= nil)
    or vim.bo[buf].filetype == "AgenticChat"
end

-- Double-click a path in either panel does the same, in Normal or terminal mode, even
-- when the click comes from the code window. Anywhere else it's the usual double-click.
for _, mode in ipairs({ "n", "t" }) do
  vim.keymap.set(mode, "<2-LeftMouse>", function()
    local m = vim.fn.getmousepos()
    if m.winid == 0 or m.line == 0 or not is_claude_panel(vim.api.nvim_win_get_buf(m.winid)) then
      return "<2-LeftMouse>"
    end
    vim.schedule(function()
      vim.cmd.stopinsert()
      vim.api.nvim_set_current_win(m.winid)
      pcall(vim.api.nvim_win_set_cursor, m.winid, { m.line, m.column - 1 })
      claude_gf()
    end)
    return ""
  end, { expr = true, desc = "Open file under mouse from the Claude panel" })
end

vim.api.nvim_create_autocmd({ "TermOpen", "FileType" }, {
  callback = function(ev)
    if is_claude_panel(ev.buf) then
      for _, key in ipairs({ "gf", "gF" }) do
        vim.keymap.set("n", key, claude_gf, { buffer = ev.buf, desc = "Open file under cursor in code window" })
      end
    end
  end,
})
