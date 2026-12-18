-- Сценарии «раскрасить буфер» через порты-двойники в памяти; ответы домена — таблица значений двойника.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local doubles = require("integration.doubles")
local memory = require("md_callouts.infrastructure.memory")
local Store = require("md_callouts.infrastructure.store")

local KINDS = {
  ["!"] = { symbol = "!", group = "MdCalloutBang", icon = "B" },
  ["?"] = { symbol = "?", group = "MdCalloutAsk", icon = "A" },
}
local BUF = 1

local env
local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      env = doubles.install(KINDS)
    end,
    post_case = doubles.restore,
  },
})

local function ports(lines)
  return { buffer = memory.buffer(lines), marks = memory.marks(), store = Store.new() }
end

local function rows(marks)
  local out = {}
  for row in pairs(marks.dump(BUF)) do
    out[#out + 1] = row
  end
  table.sort(out)
  return out
end

T["full красит выноски буфера и кладёт снимок в память"] = function()
  local p = ports({ "- ! a", "текст", "- ? b" })
  require("md_callouts.application.paint_buffer").full(p, KINDS, BUF)
  eq(rows(p.marks), { 0, 2 })
  eq(p.marks.dump(BUF)[2].group, "MdCalloutAsk")
  eq(p.marks.anchors(BUF, 0), { { col = 2, end_col = 3, marker = 0 } })
  eq(p.store.get(BUF):line_count(), 3)
end

T["full сначала снимает прежние метки: после перечитывания в короткий буфер меток ниже конца нет"] = function()
  local p = ports({ "- ! a", "- ! b", "- ! c" })
  local scenario = require("md_callouts.application.paint_buffer")
  scenario.full(p, KINDS, BUF)
  eq(rows(p.marks), { 0, 1, 2 })
  p.buffer.set({ "- ? x" })
  scenario.full(p, KINDS, BUF)
  eq(rows(p.marks), { 0 })
  eq(p.marks.dump(BUF)[0].group, "MdCalloutAsk")
end

T["edited переставляет метки только строк из ответа rescan"] = function()
  local p = ports({ "- ! a", "- ! b", "- ! c", "- ! d" })
  local scenario = require("md_callouts.application.paint_buffer")
  scenario.full(p, KINDS, BUF)
  -- в двойнике marks третья строка — чужое состояние: правка её не касается и метка остаётся прежней
  p.buffer.set({ "- ? a", "- ! b", "- ? c", "- ! d" })
  scenario.edited(p, KINDS, BUF, { first = 0, last_old = 1, last_new = 1 })
  eq(env.calls.rescan[1], { first = 0, last_old = 1, last_new = 1 })
  eq(p.marks.dump(BUF)[0].group, "MdCalloutAsk")
  -- ответ — first..last_new = 0..1 вместе с last_new: третья строка не переставлена, хоть текст в буфере уже иной
  eq(p.marks.dump(BUF)[2].group, "MdCalloutBang")
  eq(p.store.get(BUF):painting(2).kind.group, "MdCalloutAsk")
end

T["edited после удаления хвоста просит порт переставить метки до конца буфера и дальше"] = function()
  local p = ports({ "- ! a", "- ! b", "- ! c" })
  local scenario = require("md_callouts.application.paint_buffer")
  scenario.full(p, KINDS, BUF)
  p.buffer.set({ "- ! a" })
  scenario.edited(p, KINDS, BUF, { first = 1, last_old = 3, last_new = 1 })
  eq(p.store.get(BUF):line_count(), 1)
  local last = p.marks.replaced[#p.marks.replaced]
  eq({ last.first, last.last >= p.buffer.line_count(BUF) }, { 1, true })
end

T["clear снимает метки и снимок буфера"] = function()
  local p = ports({ "- ! a" })
  local scenario = require("md_callouts.application.paint_buffer")
  scenario.full(p, KINDS, BUF)
  scenario.clear(p, BUF)
  eq({ rows(p.marks), p.store.get(BUF) }, { {}, nil })
end

return T
