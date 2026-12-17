--# selene: allow(unused_variable)
-- HTML-блок CommonMark: начало и конец. Каркас #2.

local M = {}

---Начало HTML-блока (условия 1–7 CommonMark 0.31.2): `<script`, `<pre`, `<style`, `<textarea`; `<!--`; `<?`; `<!X`;
---`<![CDATA[`; имя блочного тега; полный открывающий или закрывающий тег на строке одним (вид 7). Единственное
---место, где строка читается как начало HTML-блока: `opener.open` зовёт его при начале блока, и только его.
---Вид 7 не перебивает абзац (`in_paragraph`); виды 1–6 перебивают.
---@param line string
---@param col integer  байт первого знака после отступа (с 0); отступ — не больше трёх клеток, проверяет вызывающий
---@param in_paragraph boolean  открыт абзац (не ленивый случай решает вызывающий)
---@return integer|nil html_end  номер условия 1–7 (оно же условие конца) или nil — блока нет
---@hsl pure
function M.start(line, col, in_paragraph)
  return error("не сделано: шаг 2", 0)
end

---Условие конца блока 1–5 — единственное место: его читают и при начале блока (строка может открыть и закрыть
---блок разом: `<!-- x -->`), и при продолжении (`leaf_step.continue`). Конец ищется в строке от `col`; строка с
---концом принадлежит блоку. Виды 6 и 7 кончаются пустой строкой — это видит `leaf_step.continue`, здесь для них
---всегда `false`.
---@param html_end integer  номер условия 1–7
---@param line string
---@param col integer  байт, с которого ищем конец (с 0)
---@return boolean
---@hsl pure
function M.ends(html_end, line, col)
  return error("не сделано: шаг 2", 0)
end

return M
