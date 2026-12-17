-- Грамматика выноски (#2, критерии 1 и 2): примеры «выноска / не выноска» (tests/exam/cases.lua).
-- Строки выносок примера — ожидание человека; иконки, цвет в байтах и метки вне договора — ответ
-- эталона CommonMark из фикстуры (tests/fixtures/cases_callouts.json). Полный экзамен сверяет
-- фикстуру и ожидание человека с эталоном, запущенным заново.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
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

local fixture = corpus.load(corpus.cases_fixture)

local function icon_rows(projection)
  local rows = {}
  for _, s in ipairs(projection) do
    local kind, row = s:match("^(%u):([^:]+)")
    if kind == "I" then
      rows[#rows + 1] = tonumber(row) + 1
    elseif kind == "X" then
      rows[#rows + 1] = s
    end
  end
  return rows
end

for _, c in ipairs(corpus.case_docs()) do
  T[c.what .. ": " .. table.concat(c.lines, "⏎")] = function()
    child.ensure_setup()
    local got = child.probe("render", c.lines)
    eq(icon_rows(got), c.rows)
    eq(got, probe.expected(probe.decode(fixture.callouts[c.id]), c.lines))
  end
end

if exam.full then
  T["фикстура и строки выносок примеров совпадают с эталоном, запущенным заново"] = function()
    local docs = corpus.case_docs()
    eq(corpus.oracle_map(docs), fixture.callouts)
    for _, c in ipairs(docs) do
      eq(
        { c.what, icon_rows(probe.expected(probe.decode(fixture.callouts[c.id]), c.lines)) },
        { c.what, c.rows }
      )
    end
  end
end

return T
