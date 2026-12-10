-- Completions for self-contained Bun scripts (no package.json, no node_modules,
-- packages auto-installed by Bun at run time).
--
-- Neovim keeps a shadow Bun project in its cache directory holding every package
-- such scripts import, plus @types/bun. The tsserver plugin in
-- tsserver-bun-scripts resolves the scripts' imports from it. Nothing is written
-- next to the scripts: a node_modules there would switch off Bun's auto-install.
local M = {}

M.dir = vim.fs.joinpath(vim.fn.stdpath('cache'), 'bun-scripts')

local FILETYPES = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' }

local IMPORT_PATTERNS = {
  [=[from%s*["']([^"']+)["']]=],
  [=[import%s*["']([^"']+)["']]=],
  [=[import%s*%(%s*["']([^"']+)["']]=],
  [=[require%s*%(%s*["']([^"']+)["']]=],
}

--- True for a file Bun would run with auto-install: no node_modules (or
--- package.json, which makes it part of a project) here or in any parent.
function M.is_script(bufnr)
  return vim.bo[bufnr].buftype == ''
    and vim.api.nvim_buf_get_name(bufnr) ~= ''
    and vim.fs.root(bufnr, { 'node_modules', 'package.json' }) == nil
end

local builtins
local function is_builtin(name)
  if not builtins then
    builtins = {}
    local res = vim.system({ 'bun', '-e', [[console.log(require('module').builtinModules.join('\n'))]] }, { text = true }):wait()
    for _, m in ipairs(vim.split(res.stdout or '', '\n', { trimempty = true })) do
      builtins[m] = true
    end
  end
  return builtins[name]
end

--- "zod" -> "zod"; "zod@3/v4" -> "zod", "3"; nil for relative, absolute and node:/bun: imports.
local function parse(spec)
  if spec:match('^[./]') or spec:find(':', 1, true) then
    return nil
  end
  local name, rest = spec:match('^(@[^/@]+/[^/@]+)(.*)$')
  if not name then
    name, rest = spec:match('^([^/@]+)(.*)$')
  end
  if not name then
    return nil
  end
  return name, rest:match('^@([^/]+)')
end

local function installed(name)
  return vim.uv.fs_stat(vim.fs.joinpath(M.dir, 'node_modules', name, 'package.json')) ~= nil
end

local queue, queued, failed = {}, {}, {}
local running, changed = false, false

local function reload_tsserver()
  for _, client in ipairs(vim.lsp.get_clients({ name = 'ts_ls' })) do
    -- tsserver sends no reply to reloadProjects, so don't wait for one.
    client:request('workspace/executeCommand', {
      command = 'typescript.tsserverRequest',
      arguments = { 'reloadProjects', vim.NIL, { expectsResult = false } },
    })
  end
end

local function run_queue()
  if running then
    return
  end
  local spec = table.remove(queue, 1)
  if not spec then
    if changed then
      changed = false
      reload_tsserver()
    end
    return
  end
  running = true
  vim.system({ 'bun', 'add', spec }, { cwd = M.dir, text = true }, function(res)
    vim.schedule(function()
      running = false
      queued[spec] = nil
      if res.code == 0 then
        changed = true
      else
        failed[spec] = true
        vim.notify(('bun add %s failed:\n%s'):format(spec, vim.trim(res.stderr or '')), vim.log.levels.WARN)
      end
      run_queue()
    end)
  end)
end

local function enqueue(spec)
  if not (queued[spec] or failed[spec]) then
    queued[spec] = true
    table.insert(queue, spec)
  end
end

--- Install the packages a script imports into the shadow project.
function M.scan(bufnr)
  if not M.is_script(bufnr) or vim.fn.executable('bun') == 0 then
    return
  end
  vim.fn.mkdir(M.dir, 'p')
  local manifest = vim.fs.joinpath(M.dir, 'package.json')
  if not vim.uv.fs_stat(manifest) then
    vim.fn.writefile({ '{ "name": "nvim-bun-scripts", "private": true }' }, manifest)
  end

  if not installed('@types/bun') then
    enqueue('@types/bun')
  end
  for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
    for _, pattern in ipairs(IMPORT_PATTERNS) do
      for spec in line:gmatch(pattern) do
        local name, version = parse(spec)
        if name and not installed(name) and not is_builtin(name) then
          enqueue(version and (name .. '@' .. version) or name)
        end
      end
    end
  end
  run_queue()
end

function M.setup()
  local group = vim.api.nvim_create_augroup('standalone_scripts.bun', {})
  vim.api.nvim_create_autocmd('FileType', {
    group = group,
    pattern = FILETYPES,
    callback = function(ev)
      M.scan(ev.buf)
    end,
  })
  vim.api.nvim_create_autocmd('BufWritePost', {
    group = group,
    callback = function(ev)
      if vim.tbl_contains(FILETYPES, vim.bo[ev.buf].filetype) then
        M.scan(ev.buf)
      end
    end,
  })
end

return M
