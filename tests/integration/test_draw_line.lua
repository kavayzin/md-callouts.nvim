-- Сценарий «нарисовать иконки строки» на двух окнах одного буфера: у каждого свои ширины (окно с
-- `conceallevel` 2 скрывает косую, окно со строкой курсора и `concealcursor` пустым — нет); якоря и текст общие.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local doubles = require("integration.doubles")
local memory = require("md_callouts.infrastructure.memory")

local KINDS = { ["+"] = { symbol = "+", group = "MdCalloutPlus", icon = "P" } }
local BUF, WIN_HIDDEN, WIN_CURSOR = 1, 10, 11

local env
local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      env = doubles.install(KINDS)
    end,
    post_case = doubles.restore,
  },
})

local function setup(lines)
  local marks = memory.marks()
  local buffer = memory.buffer(lines)
  local scenario = require("md_callouts.application.paint_buffer")
  local store = require("md_callouts.infrastructure.store").new()
  scenario.full({ buffer = buffer, marks = marks, store = store }, KINDS, BUF)
  return { buffer = buffer, marks = marks, canvas = memory.canvas() }
end

local function draw(p, win, widths, icon_cells, row, icon)
  local ports = {
    buffer = p.buffer,
    marks = p.marks,
    canvas = p.canvas,
    view = memory.view(widths, icon_cells, win == WIN_HIDDEN),
  }
  require("md_callouts.application.draw_line").run(
    ports,
    doubles.kinds(KINDS),
    win,
    BUF,
    row,
    icon ~= false
  )
end

T["два окна одного буфера рисуют каждое по своим ширинам, якоря общие"] = function()
  local p = setup({ "- + text" })
  -- запись `+` в строке 0 — байт 2; зазор — байт 1. Окно A скрывает зазор (0), окно B — нет (1)
  draw(p, WIN_HIDDEN, { ["0:1"] = 0 }, 1, 0)
  draw(p, WIN_CURSOR, {}, 2, 0)
  eq(#p.canvas.drawn, 2)
  local a, b = p.canvas.drawn[1], p.canvas.drawn[2]
  eq({ a.win, a.cover.text, a.group }, { WIN_HIDDEN, "P1", "MdCalloutPlus" })
  eq({ b.win, b.cover.text, b.group }, { WIN_CURSOR, "P2", "MdCalloutPlus" })
  eq({ env.calls.icon[1].icon_cells, env.calls.icon[2].icon_cells }, { 1, 2 })
end

T["слоты раскладки: сначала зазор, затем знаки записи; скрыть ли остаток — ответ окна"] = function()
  local p = setup({ "- + text" })
  draw(p, WIN_HIDDEN, {}, 1, 0)
  local call = env.calls.icon[1]
  eq(call.slots, { { col = 1, end_col = 2, cells = 1 }, { col = 2, end_col = 3, cells = 1 } })
  eq({ call.icon, call.hides }, { "P", true })
  draw(p, WIN_CURSOR, {}, 1, 0)
  eq(env.calls.icon[2].hides, false)
end

T["строка без якоря и якорь, чей символ уже не вид набора, не рисуются"] = function()
  local p = setup({ "- + a", "текст" })
  draw(p, WIN_HIDDEN, {}, 1, 1)
  p.buffer.set({ "- x a", "текст" })
  draw(p, WIN_HIDDEN, {}, 1, 0)
  eq({ p.canvas.drawn, p.canvas.colored }, { {}, {} })
end

T["цвет от маркера до конца записи символа рисуется и когда иконка снята"] = function()
  local p = setup({ "- + text" })
  draw(p, WIN_HIDDEN, {}, 1, 0, false)
  eq(p.canvas.drawn, {})
  eq(p.canvas.colored, { { row = 0, col = 0, end_col = 3, group = "MdCalloutPlus" } })
end

return T
