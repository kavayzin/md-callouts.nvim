-- Разбор строки (#7): значение домена из того же снимка, что раскраска; у не-выноски — своя причина.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local Kinds = require("md_callouts.domain.kinds")
local Snapshot = require("md_callouts.domain.snapshot")
local Diagnosis = require("md_callouts.domain.diagnosis")

local kinds = assert(Kinds.build())

local function diagnose(lines, row)
  return Diagnosis.of(Snapshot.scan(lines, kinds), row, lines[row + 1], kinds)
end

local T = MiniTest.new_set()

T["выноска: раскраска снимка и символ записи"] = function()
  local lines = { "- ! купить", "  продолжение" }
  local snapshot = Snapshot.scan(lines, kinds)
  local first = diagnose(lines, 0)
  eq(first.painting, snapshot:painting(0))
  eq(first.symbol.text, "!")
  eq(first.reason, nil)
  local rest = diagnose(lines, 1)
  eq(rest.painting, snapshot:painting(1))
  eq(rest.symbol, nil)
end

T["не выноска: причины различны"] = function()
  local cases = {
    { { "абзац" }, "not_item" },
    { { "-! слитно" }, "no_gap" },
    { { "- #  нет вида" }, "unknown_symbol" },
    { { "- " }, "empty_item" },
    { { "```", "- ! код", "```" }, "code", 1 },
    { { "    - ! отступом" }, "code" },
    { { "абзац", "2. ! продолжение" }, "not_opened", 1 },
  }
  for _, case in ipairs(cases) do
    local d = diagnose(case[1], case[3] or 0)
    eq({ case[1], d.reason, d.painting }, { case[1], case[2], nil })
  end
end

return T
