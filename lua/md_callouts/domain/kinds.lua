--# selene: allow(unused_variable)
-- Набор видов выноски: умолчание плюс настройка пользователя. Каркас #2.
local Kind = require("md_callouts.domain.kind")

---Набор видов (словарь #1: «вид выноски — символ → группа и иконка; набор — настройка с умолчанием»).
---Держит правила набора: семь видов по умолчанию (`&` Note, `?` Question, `!` Important, `~` Misc, `@` Person,
---`$` Money, `%` Percent); настройка переопределяет вид по полям, `false` снимает вид; символы набора различны.
---Набор не меняют: новая настройка — новый набор.
---@class md_callouts.Kinds
---@hsl value
local Kinds = {}
Kinds.__index = Kinds

---@param overrides table<string, table|false>|nil  сырая настройка `kinds` (символ → { name, icon } или false)
---@return md_callouts.Kinds|nil
---@return string|nil err
function Kinds.build(overrides)
  error("не сделано: шаг 1", 0)
end

---@param symbol string  символ без косых (слово целиком)
---@return md_callouts.Kind|nil
function Kinds:get(symbol)
  error("не сделано: шаг 1", 0)
end

---@return string[]  символы набора по возрастанию
function Kinds:symbols()
  error("не сделано: шаг 1", 0)
end

return Kinds
