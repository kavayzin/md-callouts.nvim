--# selene: allow(unused_variable)
-- Набор видов выноски: умолчание плюс настройка пользователя. Каркас #2.
local Kind = require("md_callouts.domain.kind")

---Набор видов (словарь #1: «вид выноски — символ → группа и иконка; набор — настройка с умолчанием»).
---Держит правила набора: семь видов по умолчанию (`&` Note, `?` Question, `!` Important, `~` Misc, `@` Person,
---`$` Money, `%` Percent); настройка переопределяет вид по полям, `false` снимает вид; символы набора различны.
---Умолчания связи с темой (`theme` каждого из семи видов, не `Normal`) лежат здесь же, рядом с видами — второго
---места знания о них нет (П-4); вид, чей символ не из умолчаний, без своей `theme` связан с `Special`.
---Набор не меняют: новая настройка — новый набор.
---@class md_callouts.Kinds
---@hsl value
local Kinds = {}
Kinds.__index = Kinds

---@param overrides table<any, any>|nil  сырая настройка `kinds`: ключ — символ, значение — `{ name, icon, theme? }` или `false`
---@return md_callouts.Kinds|nil
---@return md_callouts.Refusal|nil err  путь `{ "kinds", <ключ>, … }`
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
