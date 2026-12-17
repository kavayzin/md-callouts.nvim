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

local PUNCT = "^[!\"#$%%&'()*+,%-./:;<=>?@%[\\%]^_`{|}~]"

---@param line string
---@param col integer  байт начала слова (с 0)
---@return md_callouts.Symbol|nil  nil — в `col` слова нет
function Symbol.read(line, col)
  local end_col = (line:find("[ \t]", col + 1) or #line + 1) - 1
  if end_col <= col then
    return nil
  end
  local units, text = {}, {}
  local i = col + 1
  while i <= end_col do
    local j
    if line:byte(i) == 92 and i < end_col and line:find(PUNCT, i + 1) then
      j = i + 2
      text[#text + 1] = line:sub(i + 1, i + 1)
    else
      j = i + 1 -- знак UTF-8: ведущий байт и продолжения
      while j <= end_col and line:byte(j) >= 128 and line:byte(j) < 192 do
        j = j + 1
      end
      text[#text + 1] = line:sub(i, j - 1)
    end
    units[#units + 1] = { col = i - 1, end_col = j - 1 }
    i = j
  end
  return setmetatable(
    { text = table.concat(text), col = col, end_col = end_col, units = units },
    Symbol
  )
end

---@param text any
---@return boolean ok
---@return string|nil reason  правило словами: слово символа — непустая строка без пробела, таба, CR и LF; `Kind.new` кладёт его в `Refusal`
function Symbol.check(text)
  if type(text) ~= "string" or text == "" or text:find("[ \t\r\n]") then
    return false,
      "символ — непустое слово без пробела, таба, CR и LF"
  end
  return true, nil
end

return Symbol
