-- Набор видов выноски: умолчание плюс настройка пользователя. Каркас #2.
local Kind = require("md_callouts.domain.kind")
-- ОБХОД: импорт `refusal` — отказы `{ "kinds" }`, `{ "kinds", ключ }` и путь с ключом строит сам набор, а в
-- каркасе у `kinds` импорта `refusal` нет.
local Refusal = require("md_callouts.domain.refusal")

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

-- ОБХОД: иконки умолчаний в каркасе не названы («как у list-callouts Obsidian») — знаки выбраны мной.
local DEFAULTS = {
  ["&"] = { name = "Note", icon = "✎", theme = "DiagnosticInfo" },
  ["?"] = { name = "Question", icon = "¿", theme = "DiagnosticWarn" },
  ["!"] = { name = "Important", icon = "‼", theme = "DiagnosticError" },
  ["~"] = { name = "Misc", icon = "◆", theme = "Comment" },
  ["@"] = { name = "Person", icon = "☺", theme = "Identifier" },
  ["$"] = { name = "Money", icon = "¤", theme = "String" },
  ["%"] = { name = "Percent", icon = "‰", theme = "DiagnosticHint" },
}
local OTHER_THEME = "Special"
local FIELDS = { name = true, icon = true, theme = true, color = true }

---@param overrides table<any, any>|nil  сырая настройка `kinds`: ключ — символ, значение — `{ name, icon, theme?, color? }` или `false`
---@return md_callouts.Kinds|nil
---@return md_callouts.Refusal|nil err  путь: `{ "kinds" }` (не таблица), `{ "kinds", <ключ как дан> }` (вид не таблица, не `false`; символ не слово; символ повторён), иначе `{ "kinds", <ключ как дан>, "<поле>" }` (поле `name`, `icon`, `theme` или `color`; лишний ключ — тоже его имя) — к пути `Kind.new` спереди добавляются `"kinds"` и ключ; текст собирает interface
function Kinds.build(overrides)
  if overrides ~= nil and type(overrides) ~= "table" then
    return nil,
      Refusal.new(
        { "kinds" },
        overrides,
        "набор видов — таблица «символ → { name, icon, theme? } или false»"
      )
  end
  local fields = {}
  for symbol, def in pairs(DEFAULTS) do
    fields[symbol] = def
  end
  for key, o in pairs(overrides or {}) do
    if o == false then
      fields[key] = nil
    elseif type(o) == "table" then
      for field in pairs(o) do
        if not FIELDS[field] then
          return nil,
            Refusal.new(
              { "kinds", key, field },
              o[field],
              "лишний ключ вида — допустимы name, icon, theme, color"
            )
        end
      end
      local base = DEFAULTS[key] or { theme = OTHER_THEME }
      fields[key] = {
        name = o.name or base.name,
        icon = o.icon or base.icon,
        theme = o.theme or base.theme,
        color = o.color,
      }
    else
      return nil,
        Refusal.new(
          { "kinds", key },
          o,
          "вид — таблица { name, icon, theme? } или false"
        )
    end
  end
  local by, list = {}, {}
  for key, def in pairs(fields) do
    local kind, err = Kind.new(key, def.name, def.icon, def.theme, def.color)
    if not kind then
      local path = { "kinds", key }
      if err.path[1] ~= "symbol" then
        path[3] = err.path[1]
      end
      return nil, Refusal.new(path, err.value, err.reason)
    end
    by[key] = kind
    list[#list + 1] = key
  end
  table.sort(list)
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
