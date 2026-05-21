-- Add this to your lsp.lua file
if vim.g.vscode then
  -- In VSCode, disable LSP servers but keep the plugins loaded to avoid dependency issues
  return {
    {
      "neovim/nvim-lspconfig",
      opts = {
        servers = {}, -- Empty servers for VSCode
      },
    },
  }
else
  -- Full LSP configuration for regular Neovim
  return {
    {
      "neovim/nvim-lspconfig",
      opts = {
        servers = {
          pyright = {
            on_attach = function(client, bufnr)
              -- Check for .nolint or .disable-pyright marker files
              local root_dir = client.config.root_dir
              if root_dir then
                local marker_files = { ".nolint", ".disable-pyright", ".no-lsp" }
                for _, marker in ipairs(marker_files) do -- Fixed: _ instead of *
                  if vim.fn.filereadable(root_dir .. "/" .. marker) == 1 then
                    client.stop()
                    return
                  end
                end
              end
            end,
            settings = {
              python = {
                analysis = {
                  typeCheckingMode = "off", -- Already disabled
                  autoSearchPaths = true,
                  useLibraryCodeForTypes = true,
                  diagnosticMode = "openFilesOnly", -- Already set
                  extraPaths = {
                    vim.fn.getcwd(),
                  },
                },
              },
            },
          },
        },
      },
    },
  }
end
