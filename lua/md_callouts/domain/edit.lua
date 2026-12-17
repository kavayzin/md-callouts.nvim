-- Правка буфера как значение. Каркас #2.

---Правка по `on_lines`: строки `first`..`last_old` (с 0, `last_old` не включая) заменены строками
---`first`..`last_new`. Несколько правок за такт объединяются в одну, покрывающую обе (находка Н2), — это
---правило слияния, а не память о последней правке.
---@class md_callouts.Edit
---@field first integer
---@field last_old integer
---@field last_new integer
---@hsl value
local Edit = {}
Edit.__index = Edit

---@param first integer
---@param last_old integer
---@param last_new integer
---@return md_callouts.Edit
function Edit.new(first, last_old, last_new)
  return setmetatable({ first = first, last_old = last_old, last_new = last_new }, Edit)
end

---@param next_edit md_callouts.Edit  правка в координатах текста после этой
---@return md_callouts.Edit  одна правка в координатах текста до этой, покрывающая обе
function Edit:merge(next_edit)
  -- Строки текста после этой правки от `last_new` и ниже — прежние, сдвинутые на `last_old - last_new`.
  return Edit.new(
    math.min(self.first, next_edit.first),
    self.last_old + math.max(0, next_edit.last_old - self.last_new),
    next_edit.last_new + math.max(0, self.last_new - next_edit.last_old)
  )
end

return Edit
