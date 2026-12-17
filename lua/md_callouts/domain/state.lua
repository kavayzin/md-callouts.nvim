--# selene: allow(unused_variable)
-- Состояние автомата блоков CommonMark в начале строки. Каркас #2.
local Container = require("md_callouts.domain.container")
local Leaf = require("md_callouts.domain.leaf")

---Состояние разбора в начале строки: открытые контейнеры (`Container`, снаружи внутрь) и открытый лист
---(`Leaf` или nil). Закон префикса: состояние строки r зависит только от строк 1..r — поэтому состояния равны
---по значению, а пересчёт после правки идёт до первой строки, где новое состояние равно старому.
---Правило скорости (П-2): состояние неизменно и переиспользуется. Строка, не меняющая состояние, возвращает тот
---же объект (`rawequal`), память под неё не выделяется; новый объект — только когда контейнеры или лист
---действительно сменились (`with_*`), а `equals` начинает с `rawequal`.
---Равенство контейнеров — по всем полям, включая `Container.empty`: два состояния с пустым и непустым пунктом
---различны (пустая строка после них закрывает один пункт и не закрывает другой).
---@class md_callouts.State
---@field containers md_callouts.Container[]  не меняют; общий массив у состояний, где контейнеры те же
---@field leaf md_callouts.Leaf|nil
---@hsl value
local State = {}
State.__index = State

---@param containers md_callouts.Container[]
---@param leaf md_callouts.Leaf|nil
---@return md_callouts.State  единственный конструктор значения
function State.new(containers, leaf)
  error("не сделано: шаг 2", 0)
end

---@return md_callouts.State  состояние перед первой строкой документа
function State.initial()
  error("не сделано: шаг 2", 0)
end

---@param leaf md_callouts.Leaf|nil
---@return md_callouts.State  `self`, если лист тот же (`Leaf:equals`), иначе новое
function State:with_leaf(leaf)
  error("не сделано: шаг 2", 0)
end

---@param containers md_callouts.Container[]
---@return md_callouts.State  `self`, если контейнеры те же, иначе новое
function State:with_containers(containers)
  error("не сделано: шаг 2", 0)
end

---@param other md_callouts.State
---@return boolean  равенство по значению
function State:equals(other)
  error("не сделано: шаг 2", 0)
end

return State
