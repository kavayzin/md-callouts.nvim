-- Корпуса экзамена с ожиданием из фикстур: примеры грамматики (tests/exam/cases.lua), Э1 (варианты
-- примеров спецификации) и Э2 (случайные документы по зерну). Фикстуры пишет эталон
-- (bin/exam fixtures), полный экзамен сверяет их с ним заново.
-- Фикстура хранит отпечаток своих документов (fingerprint) и сумму своих ответов (digest): правка
-- корпуса, генератора или ответов мимо эталона видна быстрому срезу (tests/exam/test_fixtures.lua).
local gen = require("exam.gen")
local spec = require("exam.spec")

local M = {}

local root = vim.fn.getcwd()
M.spec_path = root .. "/.deps/commonmark-spec/spec.txt"
M.cases_fixture = root .. "/tests/fixtures/cases_callouts.json"
M.spec_fixture = root .. "/tests/fixtures/spec_callouts.json"
M.fuzz_fixture = root .. "/tests/fixtures/fuzz_callouts.json"
M.load_fixture = root .. "/tests/fixtures/load_callouts.json"
-- Зёрна фикстуры Э2: 1..FIXTURE_SEEDS (ответы эталона, защищены суммой). Быстрый срез (bin/check)
-- берёт из них 1..FAST_SEEDS (Э-10, вердикт 7816291308: bin/check ≤ 60 с); полный экзамен — 1..100000.
M.FIXTURE_SEEDS = 1000
M.FAST_SEEDS = 300

local function read(path)
  local f = assert(io.open(path, "r"), "нет файла " .. path)
  local s = f:read("*a")
  f:close()
  return s
end

-- Примеры грамматики: { {id, lines, rows, what} }; id — номер примера.
function M.case_docs()
  local out = {}
  for i, c in ipairs(require("exam.cases")) do
    out[i] = { id = tostring(i), lines = c[1], rows = c[2], what = c[3] }
  end
  return out
end

-- Э1: { {id, lines} } по порядку корпуса.
function M.spec_docs()
  local out = {}
  for _, d in ipairs(spec.corpus(read(M.spec_path))) do
    out[#out + 1] = { id = d.id, lines = vim.split(d.text, "\n", { plain = true }) }
  end
  return out
end

-- Э2: документ зерна.
function M.fuzz_doc(seed)
  return { id = "зерно " .. seed, seed = seed, lines = gen.doc(seed) }
end

function M.fuzz_docs(n)
  local out = {}
  for s = 1, n do
    out[s] = M.fuzz_doc(s)
  end
  return out
end

-- Отпечаток документов: сменился корпус или генератор — фикстура описывает не их.
function M.fingerprint(docs)
  local parts = {}
  for i, d in ipairs(docs) do
    parts[i] = d.id .. "\1" .. table.concat(d.lines, "\n")
  end
  return vim.fn.sha256(table.concat(parts, "\0"))
end

-- Сумма ответов фикстуры (id → записи выносок) в порядке id.
function M.digest(map)
  local keys = vim.tbl_keys(map)
  table.sort(keys)
  local parts = {}
  for i, k in ipairs(keys) do
    parts[i] = k .. "=" .. table.concat(map[k], ";")
  end
  return vim.fn.sha256(table.concat(parts, "\n"))
end

function M.load(path)
  return vim.json.decode(read(path))
end

-- Ответы эталона для документов: id → записи (только документы с выносками).
function M.oracle_map(docs)
  local oracle = require("exam.oracle")
  local map = vim.empty_dict()
  for from = 1, #docs, 10000 do
    local part = vim.list_slice(docs, from, from + 9999)
    local got = oracle.callouts(
      vim.tbl_map(function(d)
        return d.lines
      end, part),
      require("exam.probe").symbols()
    )
    for i, d in ipairs(part) do
      if #got[i] > 0 then
        map[d.id] = oracle.encode(got[i])
      end
    end
  end
  return map
end

-- Пересобрать фикстуры эталоном (bin/exam fixtures).
function M.write_fixtures()
  local function save(path, docs, extra)
    local map = M.oracle_map(docs)
    local value = { fingerprint = M.fingerprint(docs), digest = M.digest(map), callouts = map }
    for k, v in pairs(extra or {}) do
      value[k] = v
    end
    local f = assert(io.open(path, "w"))
    f:write(vim.json.encode(value))
    f:write("\n")
    f:close()
  end
  save(M.cases_fixture, M.case_docs())
  save(M.spec_fixture, M.spec_docs())
  save(M.fuzz_fixture, M.fuzz_docs(M.FIXTURE_SEEDS), { seeds = M.FIXTURE_SEEDS })
  local f = assert(io.open(M.load_fixture, "w"))
  f:write(vim.json.encode(M.load_answers()))
  f:write("\n")
  f:close()
end

-- Нагрузка: для каждого размера и состояния (tests/exam/load.lua) — отпечаток документа и отпечаток
-- проекции ответа эталона. Тест сверяет с ним всю раскраску 10 000 и 100 000 строк (находка Н6).
function M.load_answers()
  local load, probe, oracle = require("exam.load"), require("exam.probe"), require("exam.oracle")
  local out = {}
  for _, n in ipairs(load.SIZES) do
    local entry = {}
    for name, lines in pairs(load.states(n)) do
      local got = oracle.callouts({ lines }, probe.symbols())[1]
      entry[name] = {
        doc = vim.fn.sha256(table.concat(lines, "\n")),
        projection = load.digest(probe.expected(got, lines)),
      }
    end
    out[tostring(n)] = entry
  end
  return out
end

return M
