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
        diagnostics = {
          -- End-of-line messages only for warnings and errors; hints like
          -- pyright's "X is not accessed" still show as greyed-out text
          virtual_text = {
            severity = { min = vim.diagnostic.severity.WARN },
          },
        },
        servers = {
          -- ruff runs through nvim-lint (plugins/linting.lua) so it follows each
          -- project's setup; without this Mason auto-starts its language server too
          ruff = { enabled = false },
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
