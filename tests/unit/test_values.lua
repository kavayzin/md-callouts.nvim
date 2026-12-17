-- Значения домена: маркер, контейнер, лист, состояние, раскраска — конструкторы, равенство, «изменить» — новое значение.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local Marker = require("md_callouts.domain.marker")
local Container = require("md_callouts.domain.container")
local Leaf = require("md_callouts.domain.leaf")
local State = require("md_callouts.domain.state")
local Painting = require("md_callouts.domain.painting")
local Kinds = require("md_callouts.domain.kinds")

local T = MiniTest.new_set()

local function marker(line, col, column)
  local m = Marker.read(line, col or 0, column or 0)
  if not m then
    return nil
  end
  return { m.col, m.end_col, m.text_col, m.width, m.empty, m.interrupts }
end

T["маркер: -, *, +, номер до девяти цифр с . или )"] = function()
  eq(marker("- x"), { 0, 1, 2, 2, false, true })
  eq(marker("* x"), { 0, 1, 2, 2, false, true })
  eq(marker("+ x"), { 0, 1, 2, 2, false, true })
  eq(marker("1. x"), { 0, 2, 3, 3, false, true })
  eq(marker("12) x"), { 0, 3, 4, 4, false, false })
  eq(marker("123456789. x"), { 0, 10, 11, 11, false, false })
  eq(marker("1234567890. x"), nil)
  eq(marker("1 x"), nil)
  eq(marker("-x"), nil)
  eq(marker("x - y"), nil)
  eq(marker("  - x", 2, 2), { 2, 3, 4, 2, false, true })
end

T["маркер: зазор 1–4 клетки входит в ширину, пять и больше — одна клетка, остальное код"] = function()
  eq(marker("-  x"), { 0, 1, 3, 3, false, true })
  eq(marker("-    x"), { 0, 1, 5, 5, false, true })
  eq(marker("-     x"), { 0, 1, 2, 2, false, true })
  eq(marker("1.   x"), { 0, 2, 5, 5, false, true })
end

T["маркер: таб после маркера считается до кратного 4"] = function()
  eq(marker("-\tx"), { 0, 1, 2, 4, false, true })
  eq(marker("1.\tx"), { 0, 2, 3, 4, false, true })
  eq(marker(">\t-\tx", 2, 4), { 2, 3, 4, 4, false, true })
  -- маркер кончается в столбце 3, таб съедает одну клетку до столбца 4: зазор в одну клетку
  eq(marker("  -\tx", 2, 2), { 2, 3, 4, 2, false, true })
  -- маркер кончается в столбце 4: таб — четыре клетки
  eq(marker("   -\tx", 3, 3), { 3, 4, 5, 5, false, true })
end

T["маркер: пустой пункт — без текста, не перебивает абзац; номер не 1 не перебивает"] = function()
  eq(marker("-"), { 0, 1, 1, 2, true, false })
  eq(marker("- "), { 0, 1, 2, 2, true, false })
  eq(marker("-      "), { 0, 1, 7, 2, true, false })
  eq(marker("1."), { 0, 2, 2, 3, true, false })
  eq(marker("2. x"), { 0, 2, 3, 3, false, false })
  eq(marker("01. x"), { 0, 3, 4, 4, false, true })
  eq(marker("1) x"), { 0, 2, 3, 3, false, true })
end

T["контейнер: значение, равенство по полям, filled — тот же пункт без признака"] = function()
  local q = Container.quote()
  eq({ q.kind, q.width, q.empty }, { "quote", 0, false })
  eq(Container.quote():equals(q), true)
  local item = Container.item(4, true)
  eq({ item.kind, item.width, item.empty }, { "item", 4, true })
  eq(item:equals(Container.item(4, true)), true)
  eq(item:equals(Container.item(4, false)), false)
  eq(item:equals(Container.item(2, true)), false)
  eq(item:equals(q), false)
  local filled = item:filled()
  eq({ filled.kind, filled.width, filled.empty }, { "item", 4, false })
  eq(item.empty, true)
  eq(rawequal(filled:filled(), filled), true)
  eq(rawequal(q:filled(), q), true)
end

T["лист: конструкторы и равенство по полям"] = function()
  local kinds = Kinds.build(nil)
  local bang, ask = kinds:get("!"), kinds:get("?")
  eq(Leaf.paragraph(nil):equals(Leaf.paragraph(nil)), true)
  eq(Leaf.paragraph(bang):equals(Leaf.paragraph(bang)), true)
  eq(Leaf.paragraph(bang):equals(Leaf.paragraph(ask)), false)
  eq(Leaf.paragraph(bang):equals(Leaf.paragraph(nil)), false)
  eq(Leaf.fence("`", 3, 0):equals(Leaf.fence("`", 3, 0)), true)
  eq(Leaf.fence("`", 3, 0):equals(Leaf.fence("~", 3, 0)), false)
  eq(Leaf.fence("`", 3, 0):equals(Leaf.fence("`", 4, 0)), false)
  eq(Leaf.fence("`", 3, 0):equals(Leaf.fence("`", 3, 2)), false)
  eq(Leaf.html(2):equals(Leaf.html(2)), true)
  eq(Leaf.html(2):equals(Leaf.html(6)), false)
  eq(Leaf.code():equals(Leaf.code()), true)
  eq(Leaf.code():equals(Leaf.paragraph(nil)), false)
  local f = Leaf.fence("~", 5, 1)
  eq({ f.type, f.char, f.len, f.indent }, { "fence", "~", 5, 1 })
  eq(Leaf.html(7).html_end, 7)
end

T["состояние: with_* возвращает self, если значение то же, иначе новое; равенство по значению"] = function()
  local s = State.initial()
  eq(s.containers, {})
  eq(s.leaf, nil)
  eq(rawequal(s:with_leaf(nil), s), true)
  eq(rawequal(s:with_containers({}), s), true)
  local para = s:with_leaf(Leaf.paragraph(nil))
  eq(rawequal(para, s), false)
  eq(para.leaf.type, "paragraph")
  eq(s.leaf, nil)
  eq(rawequal(para:with_leaf(Leaf.paragraph(nil)), para), true)
  local quoted = para:with_containers({ Container.quote() })
  eq(rawequal(quoted, para), false)
  eq(#quoted.containers, 1)
  eq(quoted.leaf.type, "paragraph")
  eq(rawequal(quoted:with_containers({ Container.quote() }), quoted), true)
  eq(quoted:equals(State.new({ Container.quote() }, Leaf.paragraph(nil))), true)
  eq(quoted:equals(para), false)
  eq(quoted:equals(quoted), true)
end

T["состояние: пустой и непустой пункт различны, пустая строка закроет один и не закроет другой"] = function()
  local empty = State.new({ Container.item(2, true) }, nil)
  local full = State.new({ Container.item(2, false) }, nil)
  eq(empty:equals(full), false)
  eq(rawequal(empty:with_containers({ Container.item(2, false) }), empty), false)
  eq(empty:with_containers({ Container.item(2, false) }):equals(full), true)
end

T["раскраска: значение; клеток после иконки — одна для любого вида"] = function()
  local kinds = Kinds.build(nil)
  local kind = kinds:get("!")
  local p = Painting.new(kind, { col = 0, end_col = 5 }, nil)
  eq({ p.kind == kind, p.color, p.anchor }, { true, { col = 0, end_col = 5 }, nil })
  for _, symbol in ipairs(kinds:symbols()) do
    eq(Painting.after(kinds:get(symbol)), 1)
  end
end

return T
