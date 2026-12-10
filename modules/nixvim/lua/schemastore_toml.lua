-- TOML schema associations for taplo, taken from the SchemaStore catalog that
-- SchemaStore.nvim bundles.
--
-- taplo 0.10 cannot parse the current SchemaStore catalog (its own default
-- catalog fails the same way), so its `schema.catalogs` setting is useless.
-- Instead we hand it `schema.associations`: absolute-URI regex -> schema URL.

local M = {}

-- Characters that are regex syntax in Rust's `regex` crate.
local META = '[%.%+%(%)|%[%]{}%^%$\\]'

-- SchemaStore fileMatch glob -> regex. A glob without a slash matches the
-- file name in any directory; `**/` matches any number of directories.
local function glob_to_regex(glob)
  local out, i = {}, 1
  while i <= #glob do
    if glob:sub(i, i + 2) == '**/' then
      out[#out + 1] = '(.*/)?'
      i = i + 3
    elseif glob:sub(i, i + 1) == '**' then
      out[#out + 1] = '.*'
      i = i + 2
    else
      local c = glob:sub(i, i)
      if c == '*' then
        out[#out + 1] = '[^/]*'
      elseif c == '?' then
        out[#out + 1] = '[^/]'
      elseif c:match(META) then
        out[#out + 1] = '\\' .. c
      else
        out[#out + 1] = c
      end
      i = i + 1
    end
  end
  return '(^|/)' .. table.concat(out) .. '$'
end

function M.associations()
  local ok, schemastore = pcall(require, 'schemastore')
  if not ok then
    return vim.empty_dict()
  end
  local associations = {}
  for _, schema in ipairs(schemastore.json.schemas()) do
    for _, glob in ipairs(schema.fileMatch or {}) do
      -- Skip exclusions ("!foo.toml"); keep only TOML files.
      if glob:sub(1, 1) ~= '!' and glob:match('%.toml$') then
        associations[glob_to_regex(glob)] = schema.url
      end
    end
  end
  return associations
end

return M
