-- Вызов эталона (tests/exam/oracle.js) из Neovim тестов: документы → выноски по закону.
-- Нужен node (>= 18) в PATH и dist/commonmark.js из bin/deps; без них — отказ с понятным текстом.
local M = {}

local root = vim.fn.getcwd()
M.dist = vim.env.MD_CALLOUTS_COMMONMARK or (root .. "/.deps/commonmark.js/dist/commonmark.js")

function M.available()
  if vim.fn.executable("node") ~= 1 then
    return false, "эталону нужен node в PATH (bin/exam)"
  end
  if vim.fn.filereadable(M.dist) ~= 1 then
    return false, "нет " .. M.dist .. " — запусти bin/deps"
  end
  return true
end

-- docs: список документов, документ — список строк. Ответ: для каждого — список
-- {row, col, sym, last, from} (tests/exam/oracle.js).
function M.callouts(docs, symbols)
  local ok, why = M.available()
  assert(ok, why)
  local texts = {}
  for i, lines in ipairs(docs) do
    texts[i] = table.concat(lines, "\n") .. "\n"
  end
  local path = vim.fn.tempname() .. ".json"
  local f = assert(io.open(path, "w"))
  f:write(vim.json.encode({ symbols = symbols, docs = texts }))
  f:close()
  local res = vim
    .system({ "node", root .. "/tests/exam/oracle.js", path }, {
      text = true,
      env = { MD_CALLOUTS_COMMONMARK = M.dist },
    })
    :wait()
  os.remove(path)
  assert(res.code == 0, "эталон упал: " .. (res.stderr or ""))
  return vim.json.decode(res.stdout)
end

-- Выноска → запись фикстуры "row:col:sym:last[:from,from…]" (from — строки после строки маркера).
function M.encode(callouts)
  local out = {}
  for _, c in ipairs(callouts) do
    local s = ("%d:%d:%s:%d"):format(c.row, c.col, c.sym, c.last)
    if #c.from > 0 then
      s = s .. ":" .. table.concat(c.from, ",")
    end
    out[#out + 1] = s
  end
  return out
end

return M
