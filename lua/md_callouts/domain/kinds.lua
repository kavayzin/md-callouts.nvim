--# selene: allow(unused_variable)
-- Набор видов выноски: умолчание плюс настройка пользователя. Каркас #2.
local Kind = require("md_callouts.domain.kind")

---Набор видов (словарь #1: «вид выноски — символ → группа и иконка; набор — настройка с умолчанием»).
---Держит правила набора: семь видов по умолчанию (`&` Note, `?` Question, `!` Important, `~` Misc, `@` Person,
---`$` Money, `%` Percent); настройка переопределяет вид по полям, `false` снимает вид; символы набора различны.
---Умолчания связи с темой (решение владельца 7814882757, п. 2) лежат здесь же, рядом с видами — второго места
---знания о них нет (П-4). Группа темы каждого из семи (всегда задана, не `Normal`, есть в любой теме):
---`&` Note — `DiagnosticInfo`; `?` Question — `DiagnosticWarn`; `!` Important — `DiagnosticError`; `~` Misc —
---`Comment`; `@` Person — `Identifier`; `$` Money — `String`; `%` Percent — `Number`. Вид, чей символ не из
---умолчаний и без своей `theme`, связан с `Special`; переопределение вида из семи без `theme` оставляет
---умолчание этого вида. Иконки умолчаний — как у list-callouts Obsidian (решение оркестратора 3 по research #2).
---Набор не меняют: новая настройка — новый набор.
---@class md_callouts.Kinds
---@hsl value
local Kinds = {}
Kinds.__index = Kinds

---@param overrides table<any, any>|nil  сырая настройка `kinds`: ключ — символ, значение — `{ name, icon, theme? }` или `false`
---@return md_callouts.Kinds|nil
---@return md_callouts.Refusal|nil err  путь: `{ "kinds" }` (не таблица), `{ "kinds", <ключ как дан> }` (вид не таблица, не `false`; символ не слово; символ повторён), иначе `{ "kinds", <ключ как дан>, "<поле>" }` (поле `name`, `icon` или `theme`) — к пути `Kind.new` спереди добавляются `"kinds"` и ключ; текст собирает interface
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
