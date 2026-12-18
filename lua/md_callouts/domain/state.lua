-- Состояние автомата блоков CommonMark в начале строки. Каркас #2.

---Состояние разбора в начале строки: открытые контейнеры (`Container`, снаружи внутрь) и открытый лист
---(`Leaf` или nil). Закон префикса: состояние строки r зависит только от строк 1..r — поэтому состояния равны
---по значению, а пересчёт после правки идёт до первой строки, где новое состояние равно старому.
---Правило скорости (П-2): состояние неизменно и переиспользуется. Строка, не меняющая состояние, возвращает тот
---же объект (`rawequal`), память под неё не выделяется; новый объект — только когда контейнеры или лист
---действительно сменились (`with_leaf`, `with`), а `equals` начинает с `rawequal`.
---Равенство контейнеров — по всем полям, включая `Container.empty`: два состояния с пустым и непустым пунктом
---различны (пустая строка после них закрывает один пункт и не закрывает другой).
---@class md_callouts.State
---@field containers md_callouts.Container[]  не меняют; общий массив у состояний, где контейнеры те же
---@field leaf md_callouts.Leaf|nil
---@hsl value
local State = {}
State.__index = State

local INITIAL = setmetatable({ containers = {}, leaf = nil }, State)

---@param a md_callouts.Leaf|nil
---@param b md_callouts.Leaf|nil
---@return boolean
---@hsl pure
local function same_leaf(a, b)
  if a == nil or b == nil then
    return rawequal(a, b)
  end
  return a:equals(b)
end

---@param a md_callouts.Container[]
---@param b md_callouts.Container[]
---@return boolean
---@hsl pure
local function same_containers(a, b)
  if rawequal(a, b) then
    return true
  end
  if #a ~= #b then
    return false
  end
  for i = 1, #a do
    if not a[i]:equals(b[i]) then
      return false
    end
  end
  return true
end

---@param containers md_callouts.Container[]
---@param leaf md_callouts.Leaf|nil
---@return md_callouts.State  единственный конструктор значения
function State.new(containers, leaf)
  return setmetatable({ containers = containers, leaf = leaf }, State)
end

---@return md_callouts.State  состояние перед первой строкой документа
function State.initial()
  return INITIAL
end

---@param leaf md_callouts.Leaf|nil
---@return md_callouts.State  `self`, если лист тот же (`Leaf:equals`), иначе новое
function State:with_leaf(leaf)
  if same_leaf(self.leaf, leaf) then
    return self
  end
  return State.new(self.containers, leaf)
end

---@param containers md_callouts.Container[]
---@param leaf md_callouts.Leaf|nil
---@return md_callouts.State  `self`, если контейнеры и лист те же, иначе новое (неизменный массив контейнеров — общий)
function State:with(containers, leaf)
  local same = same_containers(self.containers, containers)
  if same and same_leaf(self.leaf, leaf) then
    return self
  end
  return State.new(same and self.containers or containers, leaf)
end

---@param other md_callouts.State
---@return boolean  равенство по значению
function State:equals(other)
  return rawequal(self, other)
    or (same_containers(self.containers, other.containers) and same_leaf(self.leaf, other.leaf))
end

return State
