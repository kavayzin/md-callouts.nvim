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

return T
