-- ~/.config/nvim/lua/plugins/telescope.lua
-- Override LazyVim's telescope configuration with ripgrep
-- Only load in regular Neovim, not VSCode
if vim.g.vscode then
  return {}
end

return {
  "nvim-telescope/telescope.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim",
    { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
  },
  -- CRITICAL: Force immediate loading to beat snacks and LazyVim defaults
  lazy = false,
  priority = 1000,
  -- Override the default LazyVim mappings
  keys = {
    -- Override the default LazyVim mappings
    { "<leader><leader>", "<cmd>Telescope find_files<cr>", desc = "Find Files" },
    { "<leader>/", "<cmd>Telescope live_grep<cr>", desc = "Grep (Root Dir)" },
    
    -- Keep LazyVim's other useful mappings but ensure ripgrep is used
    { "<leader>ff", "<cmd>Telescope find_files<cr>", desc = "Find Files (Root Dir)" },
    { "<leader>fF", "<cmd>Telescope find_files cwd=false<cr>", desc = "Find Files (cwd)" },
    { "<leader>fg", "<cmd>Telescope live_grep<cr>", desc = "Grep (Root Dir)" },
    { "<leader>fG", "<cmd>Telescope live_grep cwd=false<cr>", desc = "Grep (cwd)" },
    
    -- Additional useful searches
    { "<leader>fw", "<cmd>Telescope grep_string<cr>", desc = "Word (Root Dir)" },
    { "<leader>fW", "<cmd>Telescope grep_string cwd=false<cr>", desc = "Word (cwd)" },
    { "<leader>fb", "<cmd>Telescope buffers sort_mru=true sort_lastused=true<cr>", desc = "Buffers" },
    { "<leader>fc", "<cmd>Telescope command_history<cr>", desc = "Command History" },
    { "<leader>fr", "<cmd>Telescope oldfiles<cr>", desc = "Recent Files" },
    
    -- Git integration
    { "<leader>gc", "<cmd>Telescope git_commits<CR>", desc = "Commits" },
    { "<leader>gs", "<cmd>Telescope git_status<CR>", desc = "Status" },
  },
  opts = function(_, opts)
    -- Ensure we start with a clean slate and override LazyVim defaults
    return {
      defaults = {
        prompt_prefix = "🔍 ",
        selection_caret = "▶ ",
        path_display = { "truncate" },
        sorting_strategy = "ascending",
        layout_strategy = "horizontal",
        layout_config = {
          horizontal = {
            prompt_position = "top",
            preview_width = 0.55,
          },
          width = 0.87,
          height = 0.80,
          preview_cutoff = 120,
        },
        -- FORCE ripgrep usage for ALL content searching (this is key!)
        vimgrep_arguments = {
          "rg",
          "--color=never",
          "--no-heading",
          "--with-filename", 
          "--line-number",
          "--column",
          "--smart-case",
          "--hidden",
          "--glob=!.git/",
        },
      },
      pickers = {
        find_files = {
          -- FORCE ripgrep for file finding
          find_command = { "rg", "--files", "--hidden", "--glob", "!.git/*" },
          theme = "dropdown",
          previewer = false,
        },
        live_grep = {
          -- EXPLICIT command override to ensure ripgrep is used from the start
          grep_command = "rg",
          additional_args = function()
            return { "--hidden", "--glob=!.git/" }
          end,
          theme = "ivy",
        },
        grep_string = {
          -- Also fix grep_string to use ripgrep
          grep_command = "rg",
          additional_args = function()
            return { "--hidden", "--glob=!.git/" }
          end,
        },
        buffers = {
          theme = "dropdown",
          previewer = false,
          initial_mode = "normal",
          sort_mru = true,
          sort_lastused = true,
        },
      },
      extensions = {
        fzf = {
          fuzzy = true,
          override_generic_sorter = true,
          override_file_sorter = true,
          case_mode = "smart_case",
        },
      },
    }
  end,
  config = function(_, opts)
    -- Force immediate setup to override LazyVim defaults
    require("telescope").setup(opts)
    require("telescope").load_extension("fzf")
    
    -- CRITICAL: Force ripgrep configuration immediately after setup
    vim.schedule(function()
      local telescope = require("telescope")
      local actions = require("telescope.actions")
      
      -- Ensure live_grep uses ripgrep from the very beginning
      telescope.setup({
        defaults = opts.defaults,
        pickers = opts.pickers,
        extensions = opts.extensions,
      })
      
      -- Double-check that ripgrep is the default grep command
      vim.g.telescope_grep_command = "rg"
    end)
  end,
}
