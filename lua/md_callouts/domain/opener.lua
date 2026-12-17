--# selene: allow(unused_variable)
-- Шаг автомата «начало блока». Каркас #2.
local Painting = require("md_callouts.domain.painting")

local M = {}

---Шаг 3 автомата: строка начинает новые блоки — цитаты (`>`), пункты (`Marker.read`), ограждение, блок кода
---отступом, HTML-блок, ATX-заголовок, разделитель, setext — или остаётся продолжением абзаца (в том числе
---ленивым). Если после маркера пункта стоит символ вида (`Symbol.read` и `Kinds:get`), пункт — выноска: ответ
---несёт раскраску строки и абзац выноски. Выноска возможна только в строке маркера и только если первый абзац
---пункта начат в ней. Правило «пункт — выноска» живёт здесь, потому что только здесь известны и маркер, и
---символ, и контекст контейнеров; снаружи его не повторяют.
---@param containers md_callouts.Container[]  контейнеры, продолжившиеся этой строкой
---@param line string
---@param col integer  байт после их префикса
---@param kinds md_callouts.Kinds
---@return md_callouts.Container[] containers  контейнеры после строки (тот же массив, если не менялись)
---@return md_callouts.Leaf|nil leaf  лист после строки
---@return md_callouts.Painting|nil painting
---@hsl pure
function M.open(containers, line, col, kinds)
  return error("не сделано: шаг 3", 0)
end

return M
