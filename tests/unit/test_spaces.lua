-- Какие знаки — пробелы, как у эталона commonmark.js; ожидания сверены с эталоном.
-- Пункт перебивает открытый абзац, только если после маркера есть текст (`Marker.interrupts`): `\f` и `\v` после
-- маркера текстом не считаются, такая строка продолжает абзац выноски (Э2, зерно 32061).
-- Начало HTML-блока (`html.start`): пробелы в теге — JS `\s` с пробелами Юникода; `\r` — обычный знак (Э-8).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local Kinds = require("md_callouts.domain.kinds")
local Snapshot = require("md_callouts.domain.snapshot")

local kinds = assert(Kinds.build())

-- Отрезки цвета выносок документа: "строка:с байта:до байта:символ".
local function colors(lines)
  local snapshot = Snapshot.scan(lines, kinds)
  local out = {}
  for row = 0, #lines - 1 do
    local p = snapshot:painting(row)
    if p then
      out[#out + 1] = ("%d:%d:%d:%s"):format(row, p.color.col, p.color.end_col, p.kind.symbol)
    end
  end
  return out
end

local T = MiniTest.new_set()

T["пункт, после маркера которого только \\f и \\v, не перебивает абзац выноски"] = function()
  eq(colors({ "- ! a", "  - \v" }), { "0:0:5:!", "1:2:5:!" })
  eq(colors({ "- ! a", "  1) \f" }), { "0:0:5:!", "1:2:6:!" })
  eq(colors({ "1. ! a", "   + \t\f\v", "lazy" }), { "0:0:6:!", "1:3:8:!", "2:0:4:!" })
end

T["пункт с текстом после \\v перебивает абзац выноски"] = function()
  eq(colors({ "- ! a", "  - \v b" }), { "0:0:5:!" })
end

T["пробелы Юникода в теге — пробелы: HTML-блок начат"] = function()
  eq(colors({ "- ! a", "  <div\194\160x" }), { "0:0:5:!" })
  eq(colors({ "- ! a", "  <script\194\160x" }), { "0:0:5:!" })
  eq(colors({ "- ! a", "  <div\226\128\131x" }), { "0:0:5:!" })
  eq(colors({ "<a\194\160b=1>", "- ! a" }), {})
  eq(colors({ "- ! a", "", "<a\194\160href=x>", "- ! b" }), { "0:0:5:!" })
end

T["\\r в теге — не пробел: HTML-блока нет"] = function()
  eq(colors({ "- ! a", "  <div\r" }), { "0:0:5:!", "1:2:7:!" })
  eq(colors({ "<a\rb=1>", "- ! a" }), { "1:0:5:!" })
end

return T
