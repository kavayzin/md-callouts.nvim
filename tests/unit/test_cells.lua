-- Клетки строки: столбец с табами по 4, первый непробельный знак, сдвиг на N клеток, частичный таб.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local cells = require("md_callouts.domain.cells")
local gen = require("exam.gen")
local support = require("unit.support")

local T = MiniTest.new_set()

T["столбец: таб — до ближайшего кратного 4, прочий знак — одна клетка"] = function()
  eq(cells.column("", 0), 0)
  eq(cells.column("abc", 3), 3)
  eq(cells.column("\tx", 1), 4)
  eq(cells.column(" \tx", 2), 4)
  eq(cells.column("   \tx", 4), 4)
  eq(cells.column("    \tx", 5), 8)
  eq(cells.column("\t\tx", 2), 8)
  eq(cells.column("é\tx", 3), 4) -- é — один знак в два байта
end

T["первый непробельный: отступ в клетках"] = function()
  eq({ cells.first_nonblank("  x", 0, 0) }, { 2, 2, 2 })
  eq({ cells.first_nonblank("\tx", 0, 0) }, { 1, 4, 4 })
  eq({ cells.first_nonblank(" \t x", 0, 0) }, { 3, 5, 5 })
  eq({ cells.first_nonblank("x", 0, 0) }, { 0, 0, 0 })
  eq({ cells.first_nonblank("   ", 0, 0) }, { 3, 3, 3 })
  eq({ cells.first_nonblank("- x", 1, 1) }, { 2, 2, 1 })
end

T["частичный таб: остаток таба — отступ, считается как виртуальные пробелы"] = function()
  -- таб занимает клетки 0..3, префикс съел две: остаток две клетки, байт — тот же таб
  eq({ cells.first_nonblank("\tfoo", 0, 2) }, { 1, 4, 2 })
  eq({ cells.first_nonblank("\t foo", 0, 2) }, { 2, 5, 3 })
  eq({ cells.shift("\tfoo", 0, 0, 2) }, { 0, 2 })
  eq({ cells.shift("\tfoo", 0, 2, 2) }, { 1, 4 })
  eq({ cells.shift("\tfoo", 0, 2, 1) }, { 0, 3 })
  eq({ cells.shift("\tfoo", 0, 3, 1) }, { 1, 4 })
end

T["сдвиг: по пробелам и табам, на непробельном знаке останавливается"] = function()
  eq({ cells.shift("    x", 0, 0, 2) }, { 2, 2 })
  eq({ cells.shift("  x", 0, 0, 4) }, { 2, 2 })
  eq({ cells.shift("\t\tx", 0, 0, 4) }, { 1, 4 })
  eq({ cells.shift("\t\tx", 0, 0, 5) }, { 1, 5 })
  eq({ cells.shift("x", 0, 0, 0) }, { 0, 0 })
end

T["сдвиг по клеткам согласован с первым непробельным на случайных отступах"] = function()
  local pieces = { " ", " ", "\t", "  " }
  for seed = 1, 500 do
    local r = gen.rng(seed)
    local line = ""
    for _ = 1, r.int(6) do
      line = line .. r.pick(pieces)
    end
    line = line .. "x"
    local col, column = 0, r.int(3) - 1
    local at, now, indent = cells.first_nonblank(line, col, column)
    -- сдвинуть на весь отступ — прийти в ту же клетку и на тот же знак
    local col2, column2 = cells.shift(line, col, column, indent)
    support.same(
      ("зерно %d: %s"):format(seed, vim.inspect(line)),
      { col2, column2 },
      { at, now }
    )
    -- сдвиг на часть отступа не уходит дальше и остаток отступа сохраняется
    if indent > 1 then
      local c3, k3 = cells.shift(line, col, column, 1)
      local _, _, rest = cells.first_nonblank(line, c3, k3)
      support.same(("зерно %d: остаток"):format(seed), rest, indent - 1)
    end
  end
end

return T
