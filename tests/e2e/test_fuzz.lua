-- Э2. Дифференциальный фаззинг: случайные документы генератора с зерном (вложенность, цитаты, код,
-- HTML, экранирование, табы, юникод) — раскраска совпадает с эталоном commonmark.js.
-- Быстрый срез (bin/check): зёрна 1..1000 по фикстуре. Полный (bin/exam): зёрна 1..100000,
-- эталон запускается на ходу. Зерно падения печатается; MD_CALLOUTS_SEED=<зерно> bin/exam fuzz
-- повторяет ровно этот документ.
local MiniTest = require("mini.test")
local exam = require("exam.child")
local corpus = require("exam.corpus")
local probe = require("exam.probe")
local child = exam.new()

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      child.boot()
    end,
    post_once = child.stop,
  },
})

local fixture = corpus.load(corpus.fuzz_fixture)

local function run(seeds, want_of)
  child.ensure_setup()
  local fails = {}
  for from = 1, #seeds, 1000 do
    local part = vim.list_slice(seeds, from, from + 999)
    local wants = want_of(part)
    local items = {}
    for i, s in ipairs(part) do
      local d = corpus.fuzz_doc(s)
      d.want = wants[i]
      items[i] = d
    end
    vim.list_extend(fails, child.lua("return require('exam.probe').check_docs(...)", { items, 1 }))
    if #fails > 0 then
      local seed = fails[1]:match("^зерно (%d+)")
      fails[1] = fails[1] .. ("\n\nповтор: MD_CALLOUTS_SEED=%s bin/exam fuzz"):format(seed)
      break
    end
  end
  exam.fail_if(
    fails,
    ("Э2, фаззинг против эталона (%d документов)"):format(#seeds)
  )
end

local function oracle_wants(part)
  local docs = vim.tbl_map(function(s)
    return corpus.fuzz_doc(s).lines
  end, part)
  return require("exam.oracle").callouts(docs, probe.SYMBOLS)
end

local single = tonumber(vim.env.MD_CALLOUTS_SEED or "")

if single then
  T["документ зерна MD_CALLOUTS_SEED совпадает с эталоном"] = function()
    run({ single }, oracle_wants)
  end
elseif exam.full then
  T["100000 случайных документов совпадают с эталоном"] = function()
    local seeds = {}
    for s = 1, 100000 do
      seeds[s] = s
    end
    run(seeds, oracle_wants)
  end
else
  T["1000 случайных документов совпадают с эталоном (фикстура)"] = function()
    local seeds = {}
    for s = 1, fixture.seeds do
      seeds[s] = s
    end
    run(seeds, function(part)
      return vim.tbl_map(function(s)
        return probe.decode(fixture.callouts[corpus.fuzz_doc(s).id])
      end, part)
    end)
  end
end

if exam.full and not single then
  T["фикстура быстрого среза совпадает с эталоном, запущенным заново"] = function()
    MiniTest.expect.equality(corpus.oracle_map(corpus.fuzz_docs(fixture.seeds)), fixture.callouts)
  end
end

return T
