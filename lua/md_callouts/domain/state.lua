--# selene: allow(unused_variable)
-- Состояние автомата блоков CommonMark в начале строки. Каркас #2.

---Состояние разбора в начале строки: контейнеры (цитаты, пункты с отступами), открытый блок кода, открытый
---абзац выноски. Закон префикса: состояние строки r зависит только от строк 1..r — поэтому состояния равны
---по значению, а пересчёт после правки идёт до первой строки, где новое состояние равно старому.
---@class md_callouts.State
---@hsl value
local State = {}
State.__index = State

---@return md_callouts.State  состояние перед первой строкой документа
function State.initial()
  error("не сделано: шаг 2", 0)
end

---@param other md_callouts.State
---@return boolean  равенство по значению
function State:equals(other)
  error("не сделано: шаг 2", 0)
end

return State
