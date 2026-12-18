-- Символ в тексте строки: слово после маркера и его запись. Каркас #2.

---Символ, прочитанный из строки (словарь #1; модель владельца 7809742004). Правило «что в строке — символ»:
---слово от `col` до пробела, таба или конца строки целиком (`!!`, `->`); `\` перед пунктуацией ASCII — запись
---этого знака (`\+` — символ `+`), `\\+` — слово `\+`. `Symbol:chars` — знаки записи, косая — отдельный знак:
---раскладка иконки считает ширину каждого в окне. Знаки считаются по запросу, а не при чтении: разбор читает
---слово после маркера у каждого пункта, а знаки нужны только рисованию выноски (П-2).
---@class md_callouts.Symbol
---@field text string       символ без косых
---@field col integer       первый байт записи в строке (с 0)
---@field end_col integer   байт после записи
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
  -- текст — слово без косых записей: кусок до каждой косой и остаток
  local text, from, i = "", col + 1, col + 1
  while i <= end_col do
    if line:byte(i) == 92 and i < end_col and line:find(PUNCT, i + 1) then
      text, from = text .. line:sub(from, i - 1), i + 1
      i = i + 1
    end
    i = i + 1
  end
  return setmetatable(
    { text = text .. line:sub(from, end_col), col = col, end_col = end_col },
    Symbol
  )
end

---@param line string  строка, из которой символ прочитан
---@return {col:integer, end_col:integer}[]  знаки записи UTF-8 (байты с 0, `end_col` не включая)
function Symbol:chars(line)
  local chars = {}
  for i = self.col, self.end_col - 1 do
    local byte = line:byte(i + 1)
    if byte >= 128 and byte < 192 and #chars > 0 then
      chars[#chars].end_col = i + 1
    else
      chars[#chars + 1] = { col = i, end_col = i + 1 }
    end
  end
  return chars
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
