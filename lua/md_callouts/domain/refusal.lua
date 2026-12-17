-- Отказ как значение: что в настройке неверно. Каркас #2.

---Отказ построить значение домена (CLAUDE.md: «отказ — значением»). Единственное место, где домен говорит, что
---неверно: путь поля, полученное значение и правило словами. Текст для пользователя домен не собирает: запись
---значения (`vim.inspect`) — дело `interface` (одно место, `plugin.setup`), в домене `vim` нет и второй записи
---значения быть не должно. Конструкторы `Kind`, `Kinds`, `Options` возвращают `nil, Refusal`.
---@class md_callouts.Refusal
---@field path any[]    путь поля в настройке по порядку: имена полей — строки, ключ набора — как его дал пользователь (в том числе число, если дал число): `{ "kinds", <ключ>, "icon" }`; `Kind.new` отдаёт путь из одного имени, `Kinds.build` и `Options.new` дописывают начало
---@field value any     полученное значение, как есть
---@field reason string правило словами («символ — слово без пробела, таба, CR и LF»)
---@hsl value
local Refusal = {}
Refusal.__index = Refusal

---@param path any[]
---@param value any
---@param reason string
---@return md_callouts.Refusal
function Refusal.new(path, value, reason)
  return setmetatable({ path = path, value = value, reason = reason }, Refusal)
end

return Refusal
