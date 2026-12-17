-- Символ в тексте строки: слово после маркера и его запись. Каркас #2.

---Символ, прочитанный из строки (словарь #1; модель владельца 7809742004). Правило «что в строке — символ»:
---слово от `col` до пробела, таба или конца строки целиком (`!!`, `->`); `\` перед пунктуацией ASCII — запись
---этого знака (`\+` — символ `+`), `\\+` — слово `\+`. `Symbol:units` — записи по знакам (`\+` одна запись из
---двух байтов): раскладка иконки считает их ширину в окне и прячет по одной. Записи считаются по запросу, а не
---при чтении: разбор читает слово после маркера у каждого пункта, а записи нужны только рисованию выноски (П-2).
---@class md_callouts.Symbol
---@field text string       символ без косых
---@field col integer       первый байт записи в строке (с 0)
---@field end_col integer   байт после записи
---@hsl value
local Symbol = {}
Symbol.__index = Symbol

local PUNCT = "^[!\"#$%%&'()*+,%-./:;<=>?@%[\\%]^_`{|}~]"

---Конец записи знака, начатой байтом `i` (с 1) слова, кончающегося байтом `end_col`: `\` с пунктуацией ASCII за ним —
---одна запись (`escaped`), иначе знак UTF-8 — ведущий байт и продолжения. Единственное место правила записи: по нему
---читаются и `text`, и `units`.
---@param line string
---@param i integer
---@param end_col integer
---@return integer j  байт после записи (с 1)
---@return boolean escaped
---@hsl pure
local function unit_end(line, i, end_col)
  if line:byte(i) == 92 and i < end_col and line:find(PUNCT, i + 1) then
    return i + 2, true
  end
  local j = i + 1
  while j <= end_col and line:byte(j) >= 128 and line:byte(j) < 192 do
    j = j + 1
  end
  return j, false
end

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
    local j, escaped = unit_end(line, i, end_col)
    if escaped then
      text, from = text .. line:sub(from, i - 1), i + 1
    end
    i = j
  end
  return setmetatable(
    { text = text .. line:sub(from, end_col), col = col, end_col = end_col },
    Symbol
  )
end

---@param line string  строка, из которой символ прочитан
---@return {col:integer, end_col:integer}[]  записи по знакам (байты с 0, `end_col` не включая)
function Symbol:units(line)
  local units, i = {}, self.col + 1
  while i <= self.end_col do
    local j = unit_end(line, i, self.end_col)
    units[#units + 1] = { col = i - 1, end_col = j - 1 }
    i = j
  end
  return units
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
