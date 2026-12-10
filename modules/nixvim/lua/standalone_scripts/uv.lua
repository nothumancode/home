-- basedpyright for uv: a project's .venv, and PEP 723 scripts (`uv run --script`).
--
-- A script's dependencies live in its own environment in uv's cache
-- (environments-v2). `uv sync --script` creates or updates that environment and
-- reports its interpreter; each script gets a basedpyright client bound to it.
local M = {}

local SCRIPT_CLIENT = 'basedpyright-uv'

--- The PEP 723 `# /// script` block of a buffer, or nil.
function M.metadata(bufnr)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  for i, line in ipairs(lines) do
    if line:match('^# /// script%s*$') then
      for j = i + 1, #lines do
        if lines[j]:match('^# ///%s*$') then
          return table.concat(lines, '\n', i, j)
        elseif not lines[j]:match('^#') then
          return nil
        end
      end
      return nil
    end
  end
end

--- root_dir for the regular basedpyright config: leaves scripts to their own client.
function M.root_dir(bufnr, on_dir)
  if M.metadata(bufnr) then
    return
  end
  on_dir(vim.fs.root(bufnr, vim.lsp.config.basedpyright.root_markers or { '.git' }))
end

--- before_init for the regular basedpyright config: use the project's .venv.
function M.before_init(_, config)
  -- Mutate in place: the client already holds a reference to config.settings.
  config.settings.python = config.settings.python or {}
  if not config.settings.python.pythonPath and config.root_dir then
    local python = vim.fs.joinpath(config.root_dir, '.venv', 'bin', 'python')
    if vim.uv.fs_stat(python) then
      config.settings.python.pythonPath = python
    end
  end
end

local function start_script_client(bufnr, python)
  local config = vim.deepcopy(vim.lsp.config.basedpyright)
  config.name = SCRIPT_CLIENT
  -- No workspace: a script next to unrelated files (or in $HOME) must not make
  -- basedpyright index the whole directory.
  config.root_dir = nil
  config.root_markers = nil
  config.settings = vim.tbl_deep_extend('force', config.settings or {}, { python = { pythonPath = python } })
  vim.lsp.start(config, {
    bufnr = bufnr,
    -- One client per script environment.
    reuse_client = function(client)
      return client.name == SCRIPT_CLIENT
        and not client:is_stopped()
        and vim.tbl_get(client.settings, 'python', 'pythonPath') == python
    end,
  })
end

local function sync_script(bufnr)
  local file = vim.api.nvim_buf_get_name(bufnr)
  if vim.fn.executable('uv') == 0 then
    vim.notify('uv not found: no completions for script dependencies', vim.log.levels.WARN)
    return
  end
  vim.system({ 'uv', 'sync', '--script', file, '--output-format', 'json' }, { text = true }, function(res)
    local ok, report = pcall(vim.json.decode, res.stdout or '')
    local python = ok and type(report) == 'table' and vim.tbl_get(report, 'sync', 'environment', 'python', 'path')
    vim.schedule(function()
      if not python then
        vim.notify(
          ('uv sync --script %s failed:\n%s'):format(vim.fs.basename(file), vim.trim(res.stderr or '')),
          vim.log.levels.WARN
        )
      elseif vim.api.nvim_buf_is_valid(bufnr) then
        start_script_client(bufnr, python)
      end
    end)
  end)
end

local function detach_python_clients(bufnr)
  for _, name in ipairs({ 'basedpyright', SCRIPT_CLIENT }) do
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr, name = name })) do
      vim.lsp.buf_detach_client(bufnr, client.id)
      if vim.tbl_isempty(client.attached_buffers) then
        client:stop()
      end
    end
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup('standalone_scripts.uv', {})

  vim.api.nvim_create_autocmd('FileType', {
    group = group,
    pattern = 'python',
    callback = function(ev)
      local metadata = M.metadata(ev.buf)
      vim.b[ev.buf].uv_script_metadata = metadata
      if metadata and vim.bo[ev.buf].buftype == '' then
        sync_script(ev.buf)
      end
    end,
  })

  -- Re-sync when the dependency block changes (or appears/disappears).
  vim.api.nvim_create_autocmd('BufWritePost', {
    group = group,
    callback = function(ev)
      if vim.bo[ev.buf].filetype ~= 'python' then
        return
      end
      local metadata = M.metadata(ev.buf)
      if metadata == vim.b[ev.buf].uv_script_metadata then
        return
      end
      vim.b[ev.buf].uv_script_metadata = metadata
      detach_python_clients(ev.buf)
      if metadata then
        sync_script(ev.buf)
      else
        vim.api.nvim_exec_autocmds('FileType', { group = 'nvim.lsp.enable', buffer = ev.buf })
      end
    end,
  })
end

return M
