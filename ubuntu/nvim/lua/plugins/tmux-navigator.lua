-- Disable tmux-navigator in VSCode since VSCode doesn't use tmux
return {
  "christoomey/vim-tmux-navigator",
  enabled = not vim.g.vscode, -- Only load in regular Neovim
  lazy = false,
  init = function()
    vim.g.tmux_navigator_no_mappings = 1 -- only the keys below; its default <C-\> would take Agentic's toggle
  end,
  cmd = {
    "TmuxNavigateLeft",
    "TmuxNavigateDown",
    "TmuxNavigateUp",
    "TmuxNavigateRight",
    "TmuxNavigatePrevious",
    "TmuxNavigatorProcessList",
  },
  keys = {
    { "<c-h>", "<cmd>TmuxNavigateLeft<cr>" },
    { "<c-j>", "<cmd>TmuxNavigateDown<cr>" },
    { "<c-k>", "<cmd>TmuxNavigateUp<cr>" },
    { "<c-l>", "<cmd>TmuxNavigateRight<cr>" },
    -- <C-\> toggles the Agentic chat (agentic.lua)
  },
}