-- Check if running in VSCode
local in_vscode = vim.g.vscode ~= nil

-- Common options for both VSCode and regular Neovim
vim.opt.relativenumber = false

if in_vscode then
  -- Let VS Code handle all syntax highlighting natively.
  -- Without this, Neovim's legacy :syntax engine overrides VS Code's
  -- TextMate grammars and semantic tokens from language servers.
  vim.cmd("syntax off")
else
  -- Options only for regular Neovim (not VSCode)
  -- REMOVED: vim.g.python_black_args = { "--line-length", "79" }
  -- REMOVED: vim.g.python_flake8_args = { "--max-line-length", "79" }
  -- Now tools will read project-specific configs like .flake8, pyproject.toml, etc.

  -- Name the terminal tab after the Claude panel's session, then the project folder:
  -- "✳ Partners API staff invitations · ebanking-api". The folder alone (instead of the
  -- shell's "nvim .") wasn't enough: most tabs run nvim in the same project.
  -- Claude titles a session after its topic, or after /rename <name>, and puts ◐/◑ in
  -- front while it works, ✳ while it waits for you. It sends that as the terminal title,
  -- which inside nvim only reaches the panel's b:term_title, while Ghostty shows nvim's
  -- own title. So copy it over each time it changes. No Claude running: just the folder.
  vim.opt.title = true
  local function claude_title()
    -- The panel in this tab first, then any other Claude still running
    local bufs = vim.tbl_map(vim.api.nvim_win_get_buf, vim.api.nvim_tabpage_list_wins(0))
    for _, buf in ipairs(vim.list_extend(bufs, vim.api.nvim_list_bufs())) do
      local job = vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "terminal"
        and vim.api.nvim_buf_get_name(buf):find("claude") and vim.b[buf].terminal_job_id
      local title = job and vim.fn.jobwait({ job }, 0)[1] == -1 and vim.b[buf].term_title
      if title and title ~= "" and not title:find("^term://") then -- term:// = no title sent yet
        return title
      end
    end
  end
  local function set_title()
    local claude = claude_title()
    vim.o.titlestring = (claude and claude:gsub("%%", "%%%%") .. " · " or "") -- % starts an item
      .. "%{fnamemodify(getcwd(), ':~:t')}"
  end
  set_title()
  local group = vim.api.nvim_create_augroup("claude_tab_title", { clear = true })
  vim.api.nvim_create_autocmd("TermRequest", {
    group = group,
    callback = function(ev)
      if ev.data.sequence:find("^\27%][02];") then -- OSC 0 / 2: a new title
        set_title()
      end
    end,
  })
  vim.api.nvim_create_autocmd({ "TabEnter", "TermClose", "BufWipeout" }, {
    group = group,
    callback = vim.schedule_wrap(set_title), -- after the job or buffer is really gone
  })
end
