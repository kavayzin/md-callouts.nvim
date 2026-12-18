-- Раскладка иконки (`layout.icon`) — законами на случайных слотах: полоса ячеек окна, на ней покрытия. Полоса —
-- зазор, запись символа, разделитель и текст; ячейка — знак, вторая половина широкого знака — "".
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local gen = require("exam.gen")
local Symbol = require("md_callouts.domain.symbol")
local layout = require("md_callouts.domain.layout")

local T = MiniTest.new_set()

-- Иконки: знак → ширина.
local ICONS = { { "I", 1 }, { "Щ", 2 } }

local function random_slots(r)
  local slots, byte = {}, r.int(5)
  local function slot(cells)
    slots[#slots + 1] = { col = byte, end_col = byte + r.int(4), cells = cells }
    byte = slots[#slots].end_col
  end
  slot(r.int(4))
  for _ = 1, r.int(4) do
    slot(r.int(3) - 1)
  end
  return slots
end

-- Ячейки после покрытий: у каждого слота — его ячейки (`#` — видимый знак), за записью — разделитель и `x`.
-- Покрытие ложится со своей первой ячейки; покрытие без текста убирает ячейки своих слотов.
local function paint(slots, covers, width)
  local cells, start = {}, {}
  for _, s in ipairs(slots) do
    start[s.col] = #cells + 1
    for _ = 1, s.cells do
      cells[#cells + 1] = "#"
    end
  end
  cells[#cells + 1], cells[#cells + 2] = "|", "x"
  local hidden = {}
  for _, cover in ipairs(covers) do
    local at = start[cover.col]
    if cover.text == nil then
      for _, s in ipairs(slots) do
        if s.col >= cover.col and s.end_col <= cover.end_col then
          for c = start[s.col], start[s.col] + s.cells - 1 do
            hidden[c] = true
          end
        end
      end
    else
      for _, char in ipairs(vim.fn.split(cover.text, "\\zs")) do
        cells[at] = char
        at = at + 1
        for _ = 2, char == " " and 1 or width do
          cells[at] = ""
          at = at + 1
        end
      end
    end
  end
  local out = {}
  for c, text in ipairs(cells) do
    out[#out + 1] = not hidden[c] and text or nil
  end
  return out
end

T["иконка кончается в первой видимой ячейке записи, остаток скрыт или закрыт пробелами — на случайных слотах"] = function()
  for seed = 1, 2000 do
    local r = gen.rng(seed)
    local slots, icon, hides = random_slots(r), r.pick(ICONS), r.chance(0.5)
    local gap, first, rest = slots[1].cells, nil, 0
    for i = 2, #slots do
      if first then
        rest = rest + slots[i].cells
      elseif slots[i].cells > 0 then
        first = slots[i].cells
      end
    end
    local covers = layout.icon(slots, icon[1], icon[2], hides)
    if not first then
      eq({ seed = seed, covers = covers }, { seed = seed, covers = {} })
    else
      local want = {}
      for _ = 1, gap + 1 - icon[2] do
        want[#want + 1] = " "
      end
      want[#want + 1] = icon[1]
      want[#want + 1] = icon[2] == 2 and "" or nil
      for _ = 2, first + (hides and 0 or rest) do
        want[#want + 1] = " "
      end
      want[#want + 1], want[#want + 2] = "|", "x"
      eq({ seed = seed, cells = paint(slots, covers, icon[2]) }, { seed = seed, cells = want })
    end
  end
end

T["знаки записи символа: косая — отдельный знак, знак UTF-8 — целиком"] = function()
  local function chars(line, col)
    return vim.tbl_map(function(c)
      return line:sub(c.col + 1, c.end_col)
    end, Symbol.read(line, col):chars(line))
  end
  eq(chars("- \\-\\> a", 2), { "\\", "-", "\\", ">" })
  eq(chars("- 🔥ж! a", 2), { "🔥", "ж", "!" })
  eq(Symbol.read("- \\-\\> a", 2).text, "->")
  eq(Symbol.read("- \\\\+ж\\", 2).text, "\\+ж\\")
end

return T
