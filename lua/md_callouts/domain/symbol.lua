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

local byte, sub, find, concat = string.byte, string.sub, string.find, table.concat
local BACKSLASH = 92

local H = {}

---Пунктуация ASCII по CommonMark 0.31.2; locale не участвует.
---@hsl pure
function H.is_punct(b)
  return b ~= nil
    and (
      (b >= 33 and b <= 47)
      or (b >= 58 and b <= 64)
      or (b >= 91 and b <= 96)
      or (b >= 123 and b <= 126)
    )
end

---Байтов знака UTF-8 по его первому байту.
---@hsl pure
function H.unit_size(b)
  if b >= 240 then
    return 4
  elseif b >= 224 then
    return 3
  elseif b >= 192 then
    return 2
  end
  return 1
end

---@param line string
---@param col integer  байт начала слова (с 0)
---@return md_callouts.Symbol|nil  nil — в `col` слова нет
function Symbol.read(line, col)
  local delimiter = find(line, "[ \t]", col + 1)
  local stop = delimiter and delimiter - 1 or #line
  if stop <= col then
    return nil
  end
  local word = sub(line, col + 1, stop)
  -- Слово без косой — символ как есть; с косой — кусочки записей по знакам.
  local pieces = find(word, "\\", 1, true) and {} or nil
  local units = {}
  local at = col
  while at < stop do
    local b = byte(line, at + 1)
    local size, from = nil, at + 1
    if b == BACKSLASH and H.is_punct(byte(line, at + 2)) then
      size, from = 2, at + 2
    else
      size = math.min(H.unit_size(b), stop - at)
    end
    if pieces then
      pieces[#pieces + 1] = sub(line, from, at + size)
    end
    units[#units + 1] = { col = at, end_col = at + size }
    at = at + size
  end
  return setmetatable(
    { text = pieces and concat(pieces) or word, col = col, end_col = stop, units = units },
    Symbol
  )
end

---@param text any
---@return boolean ok
---@return string|nil reason  правило словами: слово символа — непустая строка без пробела, таба, CR и LF; `Kind.new` кладёт его в `Refusal`
function Symbol.check(text)
  if type(text) ~= "string" then
    return false, "символ — строка"
  end
  if text == "" or find(text, "[ \t\r\n]") then
    return false, "символ — слово без пробела, таба, CR и LF"
  end
  return true, nil
end

return Symbol
