-- Э2. Дифференциальный фаззинг: случайные документы генератора с зерном (вложенность, цитаты, код,
-- HTML, экранирование, табы, юникод; после маркера — символы видов, составные и с косой, слова длиннее
-- символа, косая перед буквой и в конце слова) — раскраска совпадает с эталоном commonmark.js.
-- Быстрый срез (bin/check): зёрна 1..FAST_SEEDS (300) по фикстуре 1..1000. Полный (bin/exam): зёрна 1..100000,
-- эталон запускается на ходу. Зерно падения печатается; bin/exam fuzz <зерно> повторяет ровно этот
-- документ (зерно в оболочке экзамен не сжимает — bin/check и bin/exam его сбрасывают).
local MiniTest = require("mini.test")
local exam = require("exam.child")
local corpus = require("exam.corpus")
local probe = require("exam.probe")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child, "once") })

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
      fails[1] = fails[1] .. ("\n\nповтор: bin/exam fuzz %s"):format(seed)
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
  return require("exam.oracle").callouts(docs, probe.symbols())
end

local single = tonumber(vim.env.MD_CALLOUTS_SEED or "")

if single then
  T[("документ одного зерна %d совпадает с эталоном (повтор, не экзамен)"):format(
    single
  )] = function()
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
  T[("%d случайных документов совпадают с эталоном (фикстура)"):format(
    corpus.FAST_SEEDS
  )] = function()
    local seeds = {}
    for s = 1, corpus.FAST_SEEDS do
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
