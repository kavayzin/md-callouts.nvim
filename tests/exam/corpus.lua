-- Корпуса экзамена с ожиданием из фикстур: Э1 (варианты примеров спецификации) и Э2 (случайные
-- документы по зерну). Фикстуры пишет эталон (bin/exam fixtures), полный экзамен сверяет их с ним.
local gen = require("exam.gen")
local spec = require("exam.spec")

local M = {}

local root = vim.fn.getcwd()
M.spec_path = root .. "/.deps/commonmark-spec/spec.txt"
M.spec_fixture = root .. "/tests/fixtures/spec_callouts.json"
M.fuzz_fixture = root .. "/tests/fixtures/fuzz_callouts.json"
-- Зёрна быстрого среза Э2 (bin/check); полный экзамен берёт 1..100000.
M.FAST_SEEDS = 1000

local function read(path)
  local f = assert(io.open(path, "r"), "нет файла " .. path)
  local s = f:read("*a")
  f:close()
  return s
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

-- Отпечаток документов зёрен 1..n: генератор не должен меняться молча под фикстурой.
function M.fingerprint(n)
  local parts = {}
  for s = 1, n do
    parts[s] = table.concat(gen.doc(s), "\n")
  end
  return vim.fn.sha256(table.concat(parts, "\0"))
end

function M.load(path)
  return vim.json.decode(read(path))
end

-- Пересобрать обе фикстуры эталоном (bin/exam fixtures).
function M.write_fixtures()
  local oracle = require("exam.oracle")
  local symbols = require("exam.probe").SYMBOLS
  local function save(path, value)
    local f = assert(io.open(path, "w"))
    f:write(vim.json.encode(value))
    f:write("\n")
    f:close()
  end
  local docs = M.spec_docs()
  local lines = {}
  for i, d in ipairs(docs) do
    lines[i] = d.lines
  end
  local got = oracle.callouts(lines, symbols)
  local spec_map = vim.empty_dict()
  for i, d in ipairs(docs) do
    if #got[i] > 0 then
      spec_map[d.id] = oracle.encode(got[i])
    end
  end
  save(M.spec_fixture, { corpus = #docs, callouts = spec_map })

  local fuzz = {}
  for s = 1, M.FAST_SEEDS do
    fuzz[s] = gen.doc(s)
  end
  got = oracle.callouts(fuzz, symbols)
  local fuzz_map = vim.empty_dict()
  for s = 1, M.FAST_SEEDS do
    if #got[s] > 0 then
      fuzz_map[tostring(s)] = oracle.encode(got[s])
    end
  end
  save(
    M.fuzz_fixture,
    { seeds = M.FAST_SEEDS, fingerprint = M.fingerprint(M.FAST_SEEDS), callouts = fuzz_map }
  )
end

return M
