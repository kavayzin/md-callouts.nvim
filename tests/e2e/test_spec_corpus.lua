-- Э1. Корпус CommonMark: варианты примеров спецификации 0.31.2 (разделы о пунктах, списках, цитатах,
-- коде, HTML, экранировании и табах) с символом в каждой позиции после пробела — символ вида как есть,
-- записью с косой, с экранированной косой, ссылкой на знак, словом длиннее символа (tests/exam/spec.lua),
-- по кругу всех видов экзамена: составных, из трёх знаков, знаков разметки. Выноска есть тогда
-- и только тогда, когда её видит эталон commonmark.js (фикстура tests/fixtures/spec_callouts.json).
-- Быстрый срез (bin/check): все варианты с выносками и каждый десятый без; ответы фикстуры защищены
-- суммой (tests/exam/test_fixtures.lua). Полный (bin/exam): все, и фикстура сверяется с эталоном заново.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local corpus = require("exam.corpus")
local probe = require("exam.probe")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child, "once") })

local docs = corpus.spec_docs()
local fixture = corpus.load(corpus.spec_fixture)

T["выноска в варианте примера спецификации — тогда и только тогда, когда её видит эталон"] = function()
  child.ensure_setup()
  local items = {}
  for i, d in ipairs(docs) do
    local want = fixture.callouts[d.id]
    if exam.full or want or i % 10 == 0 then
      items[#items + 1] =
        { id = "пример " .. d.id, lines = d.lines, want = probe.decode(want) }
    end
  end
  local fails = {}
  for from = 1, #items, 500 do
    local part = vim.list_slice(items, from, from + 499)
    vim.list_extend(
      fails,
      child.lua("return require('exam.probe').check_docs(...)", { part, 3 - #fails })
    )
    if #fails >= 3 then
      break
    end
  end
  exam.fail_if(fails, "Э1, корпус CommonMark (" .. #items .. " документов)")
end

if exam.full then
  T["фикстура совпадает с эталоном, запущенным заново"] = function()
    local got = corpus.oracle_map(docs)
    for _, d in ipairs(docs) do
      eq({ d.id, got[d.id] or {} }, { d.id, fixture.callouts[d.id] or {} })
    end
  end
end

return T
