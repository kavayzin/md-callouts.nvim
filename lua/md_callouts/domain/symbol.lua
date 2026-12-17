--# selene: allow(unused_variable)
-- Символ в тексте строки: слово после маркера и его запись. Каркас #2.

---Символ, прочитанный из строки (словарь #1; модель владельца 7809742004). Правило «что в строке — символ»:
---слово от `col` до пробела, таба или конца строки целиком (`!!`, `->`); `\` перед пунктуацией ASCII — запись
---этого знака (`\+` — символ `+`), `\\+` — слово `\+`. `units` — записи по знакам (`\+` одна запись из двух
---байтов): раскладка иконки считает их ширину в окне и прячет по одной.
---@class md_callouts.Symbol
---@field text string       символ без косых
---@field col integer       первый байт записи в строке (с 0)
---@field end_col integer   байт после записи
---@field units {col:integer, end_col:integer}[]
---@hsl value
local Symbol = {}
Symbol.__index = Symbol

---@param line string
---@param col integer  байт начала слова (с 0)
---@return md_callouts.Symbol|nil  nil — в `col` слова нет
function Symbol.read(line, col)
  error("не сделано: шаг 1", 0)
end

---@param text any
---@return boolean ok
---@return string|nil reason  правило словами: слово символа — непустая строка без пробела, таба, CR и LF; `Kind.new` кладёт его в `Refusal`
function Symbol.check(text)
  error("не сделано: шаг 1", 0)
end

return Symbol
