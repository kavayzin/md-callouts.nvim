-- Разбор строки для пользователя (#7): выноска или причина, почему нет.
local cells = require("md_callouts.domain.cells")
local continue = require("md_callouts.domain.continue")
local Marker = require("md_callouts.domain.marker")
local Symbol = require("md_callouts.domain.symbol")

---Ответ на «что плагин понял в этой строке». Берёт раскраску из того же снимка, что рисует метки (один автомат,
---второго разбора нет); причина отказа — только когда раскраски нет. Причины: `code` (строка в блоке кода или
---HTML), `not_item` (строка не начинает пункт), `no_gap` (символ вида сразу после маркера, без пробела),
---`empty_item` (пункт без текста), `unknown_symbol` (у символа нет вида; `symbol` назван), `not_opened`
---(пункт со знакомым символом не начат этой строкой: продолжение абзаца). Текст причин — дело `interface`.
---@class md_callouts.Diagnosis
---@field painting md_callouts.Painting|nil
---@field reason "code"|"not_item"|"no_gap"|"empty_item"|"unknown_symbol"|"not_opened"|nil
---@field symbol md_callouts.Symbol|nil
---@hsl value
local Diagnosis = {}
Diagnosis.__index = Diagnosis

---Причина, почему в строке нет раскраски: читает строку в состоянии автомата в её начале.
---@param state md_callouts.State
---@param line string
---@param kinds md_callouts.Kinds
---@return string reason
---@return md_callouts.Symbol|nil symbol
---@hsl pure
local function why(state, line, kinds)
  local matched, col, column = continue.containers(state.containers, line)
  local leaf = state.leaf
  local paragraph = leaf ~= nil and leaf.type == "paragraph"
  if leaf ~= nil and not paragraph and matched == #state.containers then
    return "code"
  end
  local at, at_column, indent = cells.first_nonblank(line, col, column)
  if indent >= 4 and not paragraph then
    return "code"
  end
  local marker = Marker.read(line, at, at_column)
  if marker == nil then
    local word = line:match("^[-*+]", at + 1) and Symbol.read(line, at + 1)
    if word and kinds:get(word.text) then
      return "no_gap", word
    end
    return "not_item"
  end
  if marker.empty then
    return "empty_item"
  end
  local symbol = Symbol.read(line, marker.text_col)
  if symbol and kinds:get(symbol.text) == nil then
    return "unknown_symbol", symbol
  end
  return "not_opened", symbol
end

---@param snapshot md_callouts.Snapshot
---@param row integer  строка с 0
---@param line string  её текст
---@param kinds md_callouts.Kinds
---@return md_callouts.Diagnosis
---@hsl pure
function Diagnosis.of(snapshot, row, line, kinds)
  local painting = snapshot:painting(row)
  if painting then
    return setmetatable({ painting = painting, symbol = painting.anchor }, Diagnosis)
  end
  local reason, symbol = why(snapshot.states[row + 1], line, kinds)
  return setmetatable({ reason = reason, symbol = symbol }, Diagnosis)
end

return Diagnosis
