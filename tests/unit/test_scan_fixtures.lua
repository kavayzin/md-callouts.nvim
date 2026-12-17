-- Разбор против эталона CommonMark (commonmark.js): раскраска, которую считает домен из строк, равна ответам
-- эталона, записанным в фикстурах (tests/fixtures/*.json, сумма защищена tests/exam/test_fixtures.lua).
-- Падение называет документ: пример, вариант спецификации или зерно генератора.
local MiniTest = require("mini.test")
local corpus = require("exam.corpus")
local support = require("unit.support")

local kinds

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      kinds = support.kinds()
    end,
  },
})

local function check(docs, fixture, limit)
  local fails = {}
  for _, doc in ipairs(docs) do
    local got = support.render(doc.lines, kinds)
    local want = support.expected(fixture[doc.id], doc.lines)
    if not vim.deep_equal(got, want) then
      fails[#fails + 1] = ("%s: %s\n  строки: %s\n  получено: %s\n  ожидалось: %s"):format(
        doc.id,
        doc.what or "",
        vim.inspect(doc.lines, { newline = " ", indent = "" }),
        vim.inspect(got, { newline = " ", indent = "" }),
        vim.inspect(want, { newline = " ", indent = "" })
      )
      if #fails >= limit then
        break
      end
    end
  end
  if #fails > 0 then
    error(
      ("расхождений с эталоном: от %d\n%s"):format(
        #fails,
        table.concat(fails, "\n")
      ),
      0
    )
  end
end

T["примеры грамматики выноски совпадают с эталоном"] = function()
  check(corpus.case_docs(), corpus.load(corpus.cases_fixture).callouts, 3)
end

T["варианты примеров спецификации CommonMark совпадают с эталоном"] = function()
  check(corpus.spec_docs(), corpus.load(corpus.spec_fixture).callouts, 3)
end

T["случайные документы генератора с зерном 1..1000 совпадают с эталоном"] = function()
  check(corpus.fuzz_docs(corpus.FAST_SEEDS), corpus.load(corpus.fuzz_fixture).callouts, 3)
end

return T
