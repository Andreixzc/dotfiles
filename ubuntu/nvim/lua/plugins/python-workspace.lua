if vim.g.vscode then
  -- In VSCode, don't add extra Python workspace configuration
  return {}
else
  -- Only configure Python workspace LSP in regular Neovim
  return {
      {
        "neovim/nvim-lspconfig",
        -- This will be merged with your existing lspconfig plugin
        opts = function(_, opts)
          local util = require("lspconfig.util")
          
          -- Get Python path from venv if it exists (with proper nil checks)
          local function get_python_path(workspace)
            -- Ensure workspace is valid
            if not workspace or workspace == "" then
              workspace = vim.fn.getcwd()
            end
            
            -- Check for VIRTUAL_ENV environment variable
            local venv_path = os.getenv("VIRTUAL_ENV")
            if venv_path and venv_path ~= "" then
              local python_path = util.path.join(venv_path, "bin", "python")
              if util.path.exists(python_path) then
                return python_path
              end
            end
            
            -- Try to find a venv directory (with nil checks)
            local venv = util.find_node_modules_ancestor(workspace)
            if venv and venv ~= "" then
              local venv_dir = util.path.join(venv, "venv")
              if venv_dir then
                local python_path = util.path.join(venv_dir, "bin", "python")
                if python_path and util.path.exists(python_path) then
                  return python_path
                end
              end
            end
            
            -- Look for specific venv from your config (with nil checks)
            local home = os.getenv("HOME")
            if home and home ~= "" then
              local custom_python = util.path.join(home, "work", "venvs", "gv3", "bin", "python")
              if custom_python and util.path.exists(custom_python) then
                return custom_python
              end
            end
            
            -- Fallback to system Python
            return vim.fn.exepath("python3") or vim.fn.exepath("python") or "python"
          end
          
          -- Setup logic for Pyright (with nil checks)
          if not opts.setup or not opts.setup.pyright then
            opts.setup = opts.setup or {}
            opts.setup.pyright = function(_, server_opts)
              server_opts.before_init = function(_, config)
                if not config or not config.root_dir then
                  return
                end
                
                local workspace = config.root_dir
                config.settings = config.settings or {}
                config.settings.python = config.settings.python or {}
                config.settings.python.pythonPath = get_python_path(workspace)
                
                -- Add custom extraPaths for Django projects (with nil checks)
                local extraPaths = {}
                if workspace and workspace ~= "" then
                  table.insert(extraPaths, workspace)
                end
                
                -- If this is a Django project, add some common paths
                if workspace then
                  local manage_py = util.path.join(workspace, "manage.py")
                  local cinehub_manage = util.path.join(workspace, "cinehub", "manage.py")
                  local is_django = (manage_py and util.path.exists(manage_py)) or 
                                   (cinehub_manage and util.path.exists(cinehub_manage))
                  
                  if is_django then
                    local parent_dir = util.path.dirname(workspace)
                    if parent_dir and parent_dir ~= "" then
                      table.insert(extraPaths, parent_dir)
                    end
                  end
                end
                
                -- Update config safely
                config.settings.python.analysis = config.settings.python.analysis or {}
                config.settings.python.analysis.extraPaths = config.settings.python.analysis.extraPaths or {}
                
                -- Only extend if we have valid extraPaths
                if #extraPaths > 0 then
                  vim.list_extend(config.settings.python.analysis.extraPaths, extraPaths)
                end
              end
              
              return false  -- Let lspconfig handle the rest
            end
          end
        end
      }
    }
end
