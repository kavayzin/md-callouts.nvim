-- Набор видов выноски: умолчание плюс настройка пользователя. Каркас #2.
local Kind = require("md_callouts.domain.kind")
local Refusal = require("md_callouts.domain.refusal")
local Symbol = require("md_callouts.domain.symbol")

---Набор видов (словарь #1: «вид выноски — символ → группа и иконка; набор — настройка с умолчанием»).
---Держит правила набора: семь видов по умолчанию (`&` Note, `?` Question, `!` Important, `~` Misc, `@` Person,
---`$` Money, `%` Percent); настройка переопределяет вид по полям, `false` снимает вид; символы набора различны.
---Умолчания связи с темой (решение владельца 7814882757, п. 2) лежат здесь же, рядом с видами — второго места
---знания о них нет (П-4). Группа темы каждого из семи (всегда задана, не `Normal`, есть в любой теме):
---`&` Note — `DiagnosticInfo`; `?` Question — `DiagnosticWarn`; `!` Important — `DiagnosticError`; `~` Misc —
---`Comment`; `@` Person — `Identifier`; `$` Money — `String`; `%` Percent — `DiagnosticHint`. Вид, чей символ не из
---умолчаний и без своей `theme`, связан с `Special`; переопределение вида из семи без `theme` оставляет
---умолчание этого вида. Иконки умолчаний — знаки Юникода без Nerd Font (решение оркестратора): `&` ✎, `?` ¿, `!` ‼, `~` ◆, `@` ☺, `$` ¤, `%` ‰.
---Набор не меняют: новая настройка — новый набор.
---@class md_callouts.Kinds
---@hsl value
local Kinds = {}
Kinds.__index = Kinds

local DEFAULTS = {
  ["&"] = { name = "Note", icon = "✎", theme = "DiagnosticInfo" },
  ["?"] = { name = "Question", icon = "¿", theme = "DiagnosticWarn" },
  ["!"] = { name = "Important", icon = "‼", theme = "DiagnosticError" },
  ["~"] = { name = "Misc", icon = "◆", theme = "Comment" },
  ["@"] = { name = "Person", icon = "☺", theme = "Identifier" },
  ["$"] = { name = "Money", icon = "¤", theme = "String" },
  ["%"] = { name = "Percent", icon = "‰", theme = "DiagnosticHint" },
}

local H = {}

---Ключи таблицы по порядку: отказ при нескольких ошибках всегда один и тот же.
---@hsl pure
function H.sorted_keys(t)
  local keys = {}
  for key in pairs(t) do
    keys[#keys + 1] = key
  end
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)
  return keys
end

---@param overrides table<any, any>|nil  сырая настройка `kinds`: ключ — символ, значение — `{ name, icon, theme? }` или `false`
---@return md_callouts.Kinds|nil
---@return md_callouts.Refusal|nil err  путь: `{ "kinds" }` (не таблица), `{ "kinds", <ключ как дан> }` (вид не таблица, не `false`; символ не слово), иначе `{ "kinds", <ключ как дан>, "<поле>" }` (поле `name`, `icon` или `theme`) — к пути `Kind.new` спереди добавляются `"kinds"` и ключ; текст собирает interface
function Kinds.build(overrides)
  if overrides ~= nil and type(overrides) ~= "table" then
    return nil,
      Refusal.new({ "kinds" }, overrides, "kinds — таблица «символ → вид»")
  end
  local specs = {}
  for symbol, spec in pairs(DEFAULTS) do
    specs[symbol] = spec
  end
  for _, symbol in ipairs(H.sorted_keys(overrides or {})) do
    local given = overrides[symbol]
    local ok, reason = Symbol.check(symbol)
    if not ok then
      return nil, Refusal.new({ "kinds", symbol }, symbol, reason)
    end
    if given == false then
      specs[symbol] = nil
    elseif type(given) == "table" then
      local base = DEFAULTS[symbol] or {}
      specs[symbol] = {
        name = given.name or base.name,
        icon = given.icon or base.icon,
        theme = given.theme or base.theme or "Special",
      }
    else
      return nil,
        Refusal.new(
          { "kinds", symbol },
          given,
          "вид — таблица { name, icon, theme? } или false"
        )
    end
  end
  local by, list = {}, {}
  for _, symbol in ipairs(H.sorted_keys(specs)) do
    local spec = specs[symbol]
    local kind, refusal = Kind.new(symbol, spec.name, spec.icon, spec.theme)
    if not kind then
      return nil, Refusal.new({ "kinds", symbol, refusal.path[1] }, refusal.value, refusal.reason)
    end
    by[symbol] = kind
    list[#list + 1] = symbol
  end
  return setmetatable({ by = by, list = list }, Kinds)
end

---@param symbol string  символ без косых (слово целиком)
---@return md_callouts.Kind|nil
function Kinds:get(symbol)
  return self.by[symbol]
end

---@return string[]  символы набора по возрастанию
function Kinds:symbols()
  return { unpack(self.list) }
end

return Kinds
