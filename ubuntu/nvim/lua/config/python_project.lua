-- Works out which Python lint/format tools a project uses, based on the config
-- files committed to it (.ruff.toml, .flake8, pyproject.toml,
-- .pre-commit-config.yaml...), so Neovim runs the same tools as the project's
-- pre-commit hooks instead of one fixed set for every folder.
-- Used by plugins/linting.lua and plugins/formatting.lua.
local M = {}

local function path_of(buf_or_path)
  if type(buf_or_path) == "number" then
    return vim.api.nvim_buf_get_name(buf_or_path)
  end
  return buf_or_path
end

local function read(path)
  local f = io.open(path, "r")
  if not f then
    return nil
  end
  local content = f:read("*a")
  f:close()
  return content
end

-- Returns dir/name if it exists and, when `section` is given, contains it.
local function config_in(dir, name, section)
  local path = dir .. "/" .. name
  if not vim.uv.fs_stat(path) then
    return nil
  end
  if section and not (read(path) or ""):find(section, 1, true) then
    return nil
  end
  return path
end

local function ruff_config_in(dir)
  return config_in(dir, ".ruff.toml")
    or config_in(dir, "ruff.toml")
    or config_in(dir, "pyproject.toml", "[tool.ruff")
end

-- The rule list the ruff config picks, e.g. `select = ["E", "F", "I"]`, if any
local function ruff_select(path)
  local text = read(path) or ""
  text = text:sub(text:find("[tool.ruff", 1, true) or 1)
  return text:match("select%s*=%s*(%b[])")
end

local function flake8_config_in(dir)
  -- Same files and order flake8 itself checks
  return config_in(dir, "setup.cfg", "[flake8]")
    or config_in(dir, "tox.ini", "[flake8]")
    or config_in(dir, ".flake8", "[flake8]")
end

-- Walks up from the file's folder and returns the first non-nil match(dir).
local function find_up(file, match)
  if file == "" then
    return nil
  end
  for dir in vim.fs.parents(file) do
    local found = match(dir)
    if found then
      return found
    end
  end
end

local function nearest(file, name)
  local path = find_up(file, function(dir)
    return config_in(dir, name)
  end)
  return path and read(path) or ""
end

local function has_hook(precommit, id)
  return precommit:find("id:%s*[\"']?" .. id .. "%f[^%w_%-]") ~= nil
end

-- The nearest config decides; ruff wins when a folder has both.
-- Returns { name = "ruff" | "flake8", config = path?, select = string? }
-- `select` is nil when there's no config or the ruff config doesn't pick rules.
function M.linter(buf_or_path)
  local file = path_of(buf_or_path)
  return find_up(file, function(dir)
    local ruff = ruff_config_in(dir)
    if ruff then
      return { name = "ruff", config = ruff, select = ruff_select(ruff) }
    end
    local flake8 = flake8_config_in(dir)
    if flake8 then
      return { name = "flake8", config = flake8 }
    end
  end) or { name = "ruff" }
end

-- Formatters the project declares, or nil when it declares none.
function M.formatters(buf_or_path)
  local file = path_of(buf_or_path)
  local precommit = nearest(file, ".pre-commit-config.yaml")
  local pyproject = nearest(file, "pyproject.toml")

  if has_hook(precommit, "black") or pyproject:find("[tool.black]", 1, true) then
    local uses_isort = has_hook(precommit, "isort")
      or pyproject:find("[tool.isort]", 1, true)
      or find_up(file, function(dir)
        return config_in(dir, ".isort.cfg")
      end)
    return uses_isort and { "isort", "black" } or { "black" }
  end

  local linter = M.linter(file)
  local ruff_toml = linter.name == "ruff" and linter.config and read(linter.config) or ""
  -- A ruff-format hook, or a [format] / [tool.ruff.format] section
  if has_hook(precommit, "ruff%-format") or ruff_toml:find("format]", 1, true) then
    -- Only sort imports if the project's ruff rules include isort ("I")
    local select = linter.select or ""
    if select:find("[\"']I[\"']") or select:find("[\"']ALL[\"']") then
      return { "ruff_organize_imports", "ruff_format" }
    end
    return { "ruff_format" }
  end

  return nil
end

-- Line length passed to black by the project's pre-commit hook, e.g.
-- `args: [--line-length=79]`. The editor's black never reads that file.
function M.black_line_length(buf_or_path)
  local precommit = nearest(path_of(buf_or_path), ".pre-commit-config.yaml")
  local start = precommit:find("id:%s*[\"']?black%f[^%w_%-]")
  if not start then
    return nil
  end
  local hook = precommit:sub(start)
  -- Cut at the next "- id:" / "- repo:" entry
  local next_entry = hook:find("\n%s*%-%s+[%w_]+:")
  if next_entry then
    hook = hook:sub(1, next_entry)
  end
  return hook:match("line%-length%D-(%d+)")
end

return M
