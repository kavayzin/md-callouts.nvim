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
  local delta = self.last_new - self.last_old
  return Edit.new(
    math.min(self.first, next_edit.first),
    math.max(self.last_old, next_edit.last_old - delta),
    math.max(self.last_new, next_edit.last_old) + next_edit.last_new - next_edit.last_old
  )
end

return Edit
