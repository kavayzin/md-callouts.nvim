-- Чужие метки строк: кто ещё рисует рядом (#7). Только чтение.
local namespace = require("md_callouts.infrastructure.namespace")

local M = {}
local H = {}

---Добавить в `found` чужие метки строки: номер namespace → число меток.
---@param found table<integer, integer>
---@param buf integer
---@param row integer
---@hsl command
function H.collect(found, buf, row)
  local ours = namespace.id()
  local marks = vim.api.nvim_buf_get_extmarks(
    buf,
    -1,
    { row, 0 },
    { row, -1 },
    { details = true, overlap = true }
  )
  for _, mark in ipairs(marks) do
    local id = mark[4].ns_id
    if id ~= ours then
      found[id] = (found[id] or 0) + 1
    end
  end
end

---Сводка по номерам namespace: имя — если у namespace оно есть.
---@param found table<integer, integer>
---@return {id:integer, name:string|nil, count:integer}[]
---@hsl command
function H.list(found)
  local names = {}
  for name, id in pairs(vim.api.nvim_get_namespaces()) do
    names[id] = name
  end
  local out = {}
  for id, count in pairs(found) do
    out[#out + 1] = { id = id, name = names[id], count = count }
  end
  table.sort(out, function(a, b)
    return a.id < b.id
  end)
  return out
end

---Чужие метки на строке по namespace, безымянные — с номером.
---@param buf integer
---@param row integer
---@return {id:integer, name:string|nil, count:integer}[]
---@hsl command
function M.on_row(buf, row)
  local found = {}
  H.collect(found, buf, row)
  return H.list(found)
end

---Чужие метки на всех строках, где у плагина есть метки (выноски).
---@param buf integer
---@return {id:integer, name:string|nil, count:integer}[]
---@hsl command
function M.on_callouts(buf)
  local found, seen = {}, {}
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, namespace.id(), 0, -1, {})) do
    if not seen[mark[2]] then
      seen[mark[2]] = true
      H.collect(found, buf, mark[2])
    end
  end
  return H.list(found)
end

return M
