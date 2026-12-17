-- Раскладка иконки: слот зазора после маркера и покрытия записи символа в окне (`layout.gap`, `layout.icon`).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local gen = require("exam.gen")
local layout = require("md_callouts.domain.layout")
local Cover = require("md_callouts.domain.cover")
local support = require("unit.support")

local T = MiniTest.new_set()

local function as_tables(covers)
  return vim.tbl_map(function(c)
    return { c.col, c.end_col, c.text, c.is_icon }
  end, covers)
end

T["покрытие — значение: байты, текст, признак иконки"] = function()
  local c = Cover.new(1, 3, "x", true)
  eq({ c.col, c.end_col, c.text, c.is_icon }, { 1, 3, "x", true })
end

T["зазор: серия пробелов и табов перед записью, после маркера или `>`"] = function()
  eq(layout.gap("- ! x", 2), { col = 1, end_col = 2 })
  eq(layout.gap("-   ! x", 4), { col = 1, end_col = 4 })
  eq(layout.gap("-\t? x", 2), { col = 1, end_col = 2 })
  eq(layout.gap(">\t-\t@ x", 4), { col = 3, end_col = 4 })
  eq(layout.gap("   - % x", 5), { col = 4, end_col = 5 })
  eq(layout.gap("1. \\# x", 3), { col = 2, end_col = 3 })
  eq(layout.gap("> - \\-\\> x", 4), { col = 3, end_col = 4 })
  eq(layout.gap("- \t ! x", 4), { col = 1, end_col = 4 })
end

T["иконка в одну клетку занимает последнюю клетку записи, левее — пробелы"] = function()
  local slots = { { col = 1, end_col = 2, cells = 1 }, { col = 2, end_col = 3, cells = 1 } }
  eq(as_tables(layout.icon(slots, "B", 1, 1)), { { 1, 2, " ", false }, { 2, 3, "B", true } })
end

T["иконка шире места занимает зазор и символ одним покрытием"] = function()
  local slots = { { col = 1, end_col = 2, cells = 1 }, { col = 2, end_col = 3, cells = 1 } }
  eq(as_tables(layout.icon(slots, "🔥", 2, 1)), { { 1, 3, "🔥", true } })
end

T["скрытая косая в записи: иконка на видимой клетке, скрытые байты в покрытие входят, если иконка начинается левее"] = function()
  local slots = {
    { col = 1, end_col = 2, cells = 1 },
    { col = 2, end_col = 3, cells = 0 },
    { col = 3, end_col = 4, cells = 1 },
  }
  eq(as_tables(layout.icon(slots, "B", 1, 1)), { { 1, 2, " ", false }, { 3, 4, "B", true } })
  eq(as_tables(layout.icon(slots, "🔥", 2, 1)), { { 1, 4, "🔥", true } })
end

T["таб в зазоре: иконка начинается внутри таба — пробелы до неё в тексте покрытия"] = function()
  local slots = { { col = 1, end_col = 2, cells = 3 }, { col = 2, end_col = 3, cells = 1 } }
  eq(as_tables(layout.icon(slots, "🔥", 2, 1)), { { 1, 3, "  🔥", true } })
  eq(as_tables(layout.icon(slots, "B", 1, 1)), { { 1, 2, "   ", false }, { 2, 3, "B", true } })
end

T["запись из трёх знаков: иконка на последнем, левее пробелы по знакам"] = function()
  local slots = {
    { col = 1, end_col = 2, cells = 1 },
    { col = 2, end_col = 3, cells = 1 },
    { col = 3, end_col = 4, cells = 1 },
    { col = 4, end_col = 5, cells = 1 },
  }
  eq(
    as_tables(layout.icon(slots, "O", 1, 1)),
    { { 1, 2, " ", false }, { 2, 3, " ", false }, { 3, 4, " ", false }, { 4, 5, "O", true } }
  )
end

T["после иконки остаётся `after` клеток: больше одной — иконка левее, лишние клетки — пробелы"] = function()
  local slots = { { col = 1, end_col = 2, cells = 1 }, { col = 2, end_col = 3, cells = 1 } }
  eq(as_tables(layout.icon(slots, "B", 1, 2)), { { 1, 2, "B", true }, { 2, 3, " ", false } })
end

T["нет видимых клеток — нет покрытий"] = function()
  eq(layout.icon({ { col = 1, end_col = 2, cells = 0 } }, "B", 1, 1), {})
  eq(layout.icon({}, "B", 1, 1), {})
end

T["закон: покрытия по порядку байтов без пересечений, иконка одна и кончается перед `after` клетками"] = function()
  for seed = 1, 2000 do
    local r = gen.rng(seed)
    local slots, at = {}, 1
    for i = 1, r.int(5) do
      local size = r.int(3)
      slots[i] = { col = at, end_col = at + size, cells = r.int(4) - 1 }
      at = at + size
    end
    local icon_cells = r.int(2)
    local after = r.int(2)
    local icon = icon_cells == 1 and "B" or "🔥"
    local covers = layout.icon(slots, icon, icon_cells, after)
    local label = ("зерно %d: слоты %s, иконка %d, после %d"):format(
      seed,
      vim.inspect(slots, { newline = " ", indent = "" }),
      icon_cells,
      after
    )
    local total = 0
    for _, s in ipairs(slots) do
      total = total + s.cells
    end
    local icons, last_end, width_before_icon, width = 0, 0, nil, 0
    for _, c in ipairs(covers) do
      if c.col < last_end or c.end_col <= c.col or c.end_col > at then
        error(label .. ": порядок или границы покрытий", 0)
      end
      last_end = c.end_col
      local w = c.is_icon and (#c.text - #icon + icon_cells) or #c.text
      if c.is_icon then
        icons = icons + 1
        local prefix = #(c.text:match("^ *"))
        width_before_icon = width + prefix
      elseif c.text:find("[^ ]") then
        error(label .. ": в покрытии без иконки не пробелы", 0)
      end
      width = width + w
    end
    local stop = total - (after - 1)
    support.same(label .. ": число иконок", icons, stop > 0 and 1 or 0)
    if stop > 0 then
      -- иконка кончается за `after - 1` клеток до конца записи (если места достаточно)
      support.same(
        label .. ": конец иконки",
        width_before_icon + icon_cells,
        math.max(stop, icon_cells)
      )
    end
    if stop >= icon_cells then
      support.same(label .. ": ширина покрытий", width, total)
    end
  end
end

return T
