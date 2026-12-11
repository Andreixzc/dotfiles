-- Claude in a real Neovim chat buffer (markdown, syntax-highlighted code, thinking in its
-- own color) instead of the terminal panel from claudeClode.lua. Both can run side by side.
-- It talks to Claude through the ACP adapter, installed separately and pinned to the
-- version bundling the same Claude Code as the `claude` CLI:
--   npm i -g @agentclientprotocol/claude-agent-acp@0.94.0
-- Same login, settings, MCP servers and skills as the CLI. Sessions are shared too:
-- <leader>ar picks up one started in the terminal.
-- Codex works the same way (<leader>ax, or <localLeader>s in the chat to switch mid-conversation).
-- Its adapter bundles its own Codex, 2.3.0 ships the same 0.164.0 as the `codex` CLI:
--   npm i -g @agentclientprotocol/codex-acp@2.3.0
return {
  {
    "carlos-algms/agentic.nvim",
    enabled = not vim.g.vscode,
    --- @type agentic.PartialUserConfig
    opts = {
      provider = "claude-agent-acp",
      acp_configs = {
        -- Like claude-code.nvim's use_git_root; nil falls back to Neovim's cwd
        session_cwd = function(cwd)
          return vim.fs.root(cwd, ".git")
        end,
      },
    },
    keys = {
      { "<C-\\>", function() require("agentic").toggle() end, mode = { "n", "v", "i" }, desc = "Toggle Agentic Chat" },
      { "<leader>aa", function() require("agentic").toggle() end, mode = { "n", "v" }, desc = "Toggle Agentic Chat" },
      { "<leader>af", function() require("agentic").add_selection_or_file_to_context() end, mode = { "n", "v" }, desc = "Add file or selection to Agentic" },
      { "<leader>an", function() require("agentic").new_session() end, desc = "New Agentic session" },
      { "<leader>ax", function() require("agentic").new_session({ provider = "codex-acp" }) end, mode = { "n", "v" }, desc = "New Codex session" },
      { "<leader>ar", function() require("agentic").restore_session() end, desc = "Restore Agentic session" },
      { "<leader>ad", function() require("agentic").add_current_line_diagnostics() end, desc = "Add line diagnostics to Agentic" },
      { "<leader>aD", function() require("agentic").add_buffer_diagnostics() end, desc = "Add buffer diagnostics to Agentic" },
    },
    init = function()
      -- Agentic completes / and @ in its prompt itself; keep blink's popup out of the way
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "AgenticInput",
        callback = function(ev)
          vim.b[ev.buf].completion = false
        end,
      })
    end,
  },

  -- Headings, code blocks and lists rendered in the chat buffer, like in markdown files
  {
    "MeanderingProgrammer/render-markdown.nvim",
    optional = true,
    ft = { "AgenticChat" },
    opts = function(_, opts)
      opts.file_types = opts.file_types or { "markdown" }
      table.insert(opts.file_types, "AgenticChat")
    end,
  },

  { "folke/which-key.nvim", optional = true, opts = { spec = { { "<leader>a", group = "ai" } } } },
}
