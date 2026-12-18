-- Лист (открытый листовой блок) CommonMark. Каркас #2.

---Открытый листовой блок после строки (термин CommonMark «leaf block»): абзац — обычный или абзац выноски
---(`kind` — вид выноски, цвет ложится и на ленивые строки), блок кода с ограждением (`char`, `len`, отступ
---ограждения), блок кода отступом, HTML-блок (`html_end` — условие конца 1–7). Значение, равенство по полям.
---@class md_callouts.Leaf
---@field type "paragraph"|"fence"|"code"|"html"
---@field kind md_callouts.Kind|nil  у абзаца выноски
---@field char string|nil            у ограждения: "`" или "~"
---@field len integer|nil            у ограждения: длина открывающего ограждения
---@field indent integer|nil         у ограждения: отступ открывающего ограждения
---@field html_end integer|nil       у HTML-блока: номер условия конца (1–7)
---@hsl value
local Leaf = {}
Leaf.__index = Leaf

local PLAIN = setmetatable({ type = "paragraph" }, Leaf)
local CODE = setmetatable({ type = "code" }, Leaf)

---@param kind md_callouts.Kind|nil  nil — обычный абзац
---@return md_callouts.Leaf
function Leaf.paragraph(kind)
  if kind == nil then
    return PLAIN
  end
  return setmetatable({ type = "paragraph", kind = kind }, Leaf)
end

---@param char string
---@param len integer
---@param indent integer
---@return md_callouts.Leaf
function Leaf.fence(char, len, indent)
  return setmetatable({ type = "fence", char = char, len = len, indent = indent }, Leaf)
end

---@return md_callouts.Leaf
function Leaf.code()
  return CODE
end

---@param html_end integer
---@return md_callouts.Leaf
function Leaf.html(html_end)
  return setmetatable({ type = "html", html_end = html_end }, Leaf)
end

---@param other md_callouts.Leaf
---@return boolean
function Leaf:equals(other)
  return rawequal(self, other)
    or (
      self.type == other.type
      and rawequal(self.kind, other.kind)
      and self.char == other.char
      and self.len == other.len
      and self.indent == other.indent
      and self.html_end == other.html_end
    )
end

return Leaf
