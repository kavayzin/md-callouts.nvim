--# selene: allow(unused_variable)
-- Контейнер блоков CommonMark. Каркас #2.

---Открытый контейнер документа (термин CommonMark «container block»): цитата `>` или пункт списка с шириной
---содержимого. Значение: после построения не меняется, равенство по полям. Состояние автомата хранит контейнеры
---массивом снаружи внутрь; «добавить» и «снять» — новый массив, неизменный остаётся общим.
---Ширина пункта — правило CommonMark «отступ после префикса родителей не меньше отступа маркера плюс ширины
---маркера с зазором»: считается от конца префикса родителей, а не от начала строки, поэтому у пункта в цитате,
---чей `>` на разных строках стоит по-разному (`>* x` и `  >9. y`), ширина одна. Пустой пункт (`empty`):
---у пункта нет потомков (маркер без текста и ничего после него) — пустая строка сразу после такого пункта его
---закрывает (CommonMark: пункт начинается не больше чем с одной пустой строки). Сбрасывает признак `opener.open`:
---как только строка начинает или продолжает любой блок внутри пункта, он получает `filled()`.
---@class md_callouts.Container
---@field kind "quote"|"item"
---@field width integer   у пункта: клеток от конца префикса родителей до содержимого (отступ маркера + маркер + зазор); у цитаты — 0
---@field empty boolean   у пункта: потомков нет; у цитаты — false
---@hsl value
local Container = {}
Container.__index = Container

---@return md_callouts.Container
function Container.quote()
  error("не сделано: шаг 2", 0)
end

---@param width integer  ширина содержимого от конца префикса родителей (`Marker.width` плюс отступ маркера)
---@param empty boolean  потомков нет: маркер без текста
---@return md_callouts.Container
function Container.item(width, empty)
  error("не сделано: шаг 2", 0)
end

---@return md_callouts.Container  `self`, если пункт не пуст (и у цитаты), иначе тот же пункт с `empty = false`
function Container:filled()
  error("не сделано: шаг 2", 0)
end

---@param other md_callouts.Container
---@return boolean
function Container:equals(other)
  error("не сделано: шаг 2", 0)
end

return Container
