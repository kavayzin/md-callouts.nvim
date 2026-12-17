-- Пересчёт снимка после правки: ответ «какие строки переставить» и равенство разбору с нуля.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local Kinds = require("md_callouts.domain.kinds")
local Snapshot = require("md_callouts.domain.snapshot")
local Edit = require("md_callouts.domain.edit")

local kinds = assert(Kinds.build())

local T = MiniTest.new_set()

-- Э3, зерно 4000024, шаг 29 в малом: за такт вставка строки выше и удаление строки продолжения выноски
-- ниже. Neovim сносит метку удалённой строки в начало строки за ней — в строку `last_new` слитой правки;
-- состояния сходятся ровно там, и без неё в ответе метка оставалась лишней.
T["слитая правка: ответ включает строку last_new, куда Neovim сносит метки удалённой строки"] = function()
  local old = { "x", "- ! a", "  b", "", "y" }
  local new = { "z", "x", "- ! a", "", "y" }
  local edit = Edit.new(0, 0, 1):merge(Edit.new(3, 4, 3))
  eq({ edit.first, edit.last_old, edit.last_new }, { 0, 3, 3 })
  local _, dirty = Snapshot.scan(old, kinds):rescan(edit, #new, function(row)
    return new[row + 1]
  end, kinds)
  eq(dirty, { first = 0, last = 4 })
end

T["пересчёт пустого текста после вставки строк равен разбору с нуля"] = function()
  local new = { "- ! a", "  b" }
  local snapshot, dirty = Snapshot.scan({}, kinds):rescan(Edit.new(0, 0, 2), #new, function(row)
    return new[row + 1]
  end, kinds)
  local whole = Snapshot.scan(new, kinds)
  eq(dirty, { first = 0, last = 2 })
  eq(snapshot:line_count(), 2)
  for row = 0, 1 do
    eq(snapshot:painting(row), whole:painting(row))
  end
end

-- Закон пересчёта на случайных цепочках правок: после каждой (одиночной или слитой за такт) снимок равен
-- разбору с нуля по каждой строке, а строки вне ответа сохраняют прежнюю раскраску (их метки Neovim двигает
-- сам). Документ длиннее нескольких кусков снимка: правки режут и сшивают куски. Зерно падения — в тексте.
local gen = require("exam.gen")

local function same_painting(a, b)
  if a == nil or b == nil then
    return a == b
  end
  return rawequal(a.kind, b.kind)
    and a.color.col == b.color.col
    and a.color.end_col == b.color.end_col
    and (a.anchor and a.anchor.col) == (b.anchor and b.anchor.col)
    and (a.anchor and a.anchor.end_col) == (b.anchor and b.anchor.end_col)
    and a.text == b.text
end

-- Документ из склеенных случайных документов генератора экзамена: больше 2000 строк.
local function document(r, seed)
  local lines = {}
  while #lines < 2000 do
    vim.list_extend(lines, gen.doc(seed * 101 + r.int(100000)))
  end
  return lines
end

-- Случайная правка строк текста `lines` (меняет его) — значение `Edit` в координатах до неё. Изредка правка
-- большая: удаление сотен строк сшивает куски снимка, вставка сотен — режет на новые.
local function edit_lines(r, lines, pool)
  local n = #lines
  local first = r.int(n + 1) - 1
  local big = r.chance(0.1)
  local old = math.min(n - first, n - 1, r.int(big and 700 or 4) - 1)
  local count, from = r.int(big and 300 or 4) - 1, r.int(#pool - 300)
  for _ = 1, old do
    table.remove(lines, first + 1)
  end
  for i = 1, count do
    table.insert(lines, first + i, pool[from + i])
  end
  return Edit.new(first, first + old, first + count)
end

T["закон: пересчёт после любой цепочки правок равен разбору с нуля, строки вне ответа прежние"] = function()
  for seed = 1, 8 do
    local r = gen.rng(seed)
    local lines, pool = document(r, seed), document(r, seed + 1000)
    local snapshot = Snapshot.scan(lines, kinds)
    for step = 1, 20 do
      local edit = edit_lines(r, lines, pool)
      for _ = 1, r.int(3) - 1 do -- ещё правки за тот же такт
        edit = edit:merge(edit_lines(r, lines, pool))
      end
      local fresh, dirty = snapshot:rescan(edit, #lines, function(row)
        return lines[row + 1]
      end, kinds)
      local where = ("зерно %d, шаг %d, правка %d..%d→%d"):format(
        seed,
        step,
        edit.first,
        edit.last_old,
        edit.last_new
      )
      local whole = Snapshot.scan(lines, kinds)
      eq({ where, fresh:line_count() }, { where, #lines })
      for k, chunk in ipairs(fresh.chunks) do -- инвариант верёвки: куски непусты
        eq({ where, k, chunk.count >= 1 }, { where, k, true })
      end
      eq({ where, dirty.first <= edit.first, dirty.last >= math.min(edit.last_new + 1, #lines) }, {
        where,
        true,
        true,
      })
      local delta = edit.last_new - edit.last_old
      for row = 0, #lines - 1 do
        local ok = fresh:state(row):equals(whole:state(row))
          and same_painting(fresh:painting(row), whole:painting(row))
          and (row >= dirty.first or same_painting(fresh:painting(row), snapshot:painting(row)))
          and (
            row < dirty.last or same_painting(fresh:painting(row), snapshot:painting(row - delta))
          )
        if not ok then
          error(
            ("%s: строка %d не равна разбору с нуля или вне ответа изменилась"):format(
              where,
              row
            ),
            0
          )
        end
      end
      snapshot = fresh
    end
  end
end

return T
