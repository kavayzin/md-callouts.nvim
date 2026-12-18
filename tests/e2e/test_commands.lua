-- #7. Команда пользователя :MdCallouts — включить, выключить, переключить. Это тот же путь, что
-- enable() и disable() договора К6 #2: одно состояние, второго пути нет. Плагин сам не заводит
-- сочетаний клавиш. Метки считаются сырыми (без проекции): дубли видны.
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local child = require("exam.child").new()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.boot(12, 40)
    end,
    post_once = child.stop,
  },
})

local LINES = { "- ! купить молоко", "- обычный пункт", "- ? вопрос" }

local function open(lines)
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines or LINES)
  child.bo.filetype = "markdown"
end

-- Сырые метки нашего namespace в текущем буфере: число и проекция договора К3/К4.
local function ours()
  return child.lua([[
    local id = vim.api.nvim_get_namespaces().md_callouts
    local n = id and #vim.api.nvim_buf_get_extmarks(0, id, 0, -1, {}) or 0
    return { count = n, projection = require("exam.probe").projection(0) }
  ]])
end

-- Сырые метки буфера сходятся к раскраске того же текста с нуля в новом буфере (К5): ждём не дольше
-- 500 мс — той же задержкой, что цепочки правок #2. Ответ: { got, want } на момент выхода.
local SETTLE = [[
  local probe = require("exam.probe")
  local function raw(buf)
    local id = vim.api.nvim_get_namespaces().md_callouts
    local n = id and #vim.api.nvim_buf_get_extmarks(buf, id, 0, -1, {}) or 0
    return { count = n, projection = probe.projection(buf) }
  end
  local function scratch()
    local buf = probe.open(vim.api.nvim_buf_get_lines(0, 0, -1, false))
    local res = raw(buf)
    vim.api.nvim_buf_delete(buf, { force = true })
    return res
  end
  local want, got = scratch(), nil
  vim.wait(500, function()
    got = raw(0)
    return vim.deep_equal(got, want)
  end, 10)
  return { got = got, want = want }
]]

local function settled()
  local res = child.lua(SETTLE)
  eq(res.got, res.want)
  expect.no_equality(res.want.count, 0)
end

-- Отрицательное ожидание: за ту же задержку ничего не нарисовано.
local function stays_empty()
  child.lua("vim.wait(500, function() return false end, 50)")
  eq(ours(), { count = 0, projection = {} })
end

-- Ячейка экрана на месте символа первой строки (байт 2).
local function symbol_cell()
  return child.lua([[
    vim.cmd("redraw!")
    local p = vim.fn.screenpos(0, 1, 3)
    return vim.fn.screenstring(p.row, p.col)
  ]])
end

local function run(cmd)
  child.cmd(cmd)
end

T["Tab после :MdCallouts дополняет подкоманды enable, disable, toggle, inspect"] = function()
  open()
  child.setup()
  local got = child.fn.getcompletion("MdCallouts ", "cmdline")
  table.sort(got)
  eq(got, { "disable", "enable", "inspect", "toggle" })
  eq(child.fn.getcompletion("MdCallouts t", "cmdline"), { "toggle" })
end

T[":MdCallouts disable снимает метки и экран, правка после не рисует; enable возвращает раскраску с нуля"] = function()
  open()
  child.setup()
  eq(symbol_cell(), "B")
  run("MdCallouts disable")
  eq(ours(), { count = 0, projection = {} })
  eq(symbol_cell(), "!")
  child.api.nvim_buf_set_lines(0, 1, 2, false, { "- & теперь выноска" })
  stays_empty()
  run("MdCallouts enable")
  settled()
  eq(symbol_cell(), "B")
end

T[":MdCallouts toggle переключает то же состояние, что enable() и disable()"] = function()
  open()
  child.setup()
  child.lua([[require("md_callouts").disable()]])
  run("MdCallouts toggle")
  settled()
  run("MdCallouts toggle")
  eq(ours(), { count = 0, projection = {} })
  child.lua([[require("md_callouts").enable()]])
  settled()
  run("MdCallouts disable")
  run("MdCallouts toggle")
  settled()
  child.lua([[require("md_callouts").disable()]])
  run("MdCallouts enable")
  settled()
end

T["повторные enable и toggle не копят метки и подписки: после disable правка ничего не рисует"] = function()
  open()
  child.setup()
  run("MdCallouts enable")
  child.lua([[require("md_callouts").enable()]])
  settled()
  run("MdCallouts toggle")
  run("MdCallouts toggle")
  child.setup()
  settled()
  child.api.nvim_buf_set_lines(0, 1, 2, false, { "- & правка" })
  settled()
  run("MdCallouts disable")
  child.api.nvim_buf_set_lines(0, 1, 2, false, { "- % ещё правка" })
  stays_empty()
end

T["неизвестная подкоманда — ошибка с именем плагина и списком подкоманд, состояние прежнее"] = function()
  open()
  child.setup()
  local before = ours()
  local err = child.lua([[
    local ok, err = pcall(vim.cmd, "MdCallouts frobnicate")
    return ok and "" or tostring(err)
  ]])
  expect.no_equality(err:find("md_callouts", 1, true), nil)
  expect.no_equality(err:find("frobnicate", 1, true), nil)
  for _, sub in ipairs({ "enable", "disable", "toggle", "inspect" }) do
    expect.no_equality(err:find(sub, 1, true), nil)
  end
  eq(ours(), before)
end

-- Все сочетания всех режимов: глобальные и буфера markdown.
local MAPS = [[
  local out = {}
  for _, mode in ipairs({ "n", "v", "x", "s", "o", "i", "c", "t" }) do
    for _, m in ipairs(vim.api.nvim_get_keymap(mode)) do out[#out + 1] = mode .. " " .. m.lhs end
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(0, mode)) do out[#out + 1] = mode .. " buf " .. m.lhs end
  end
  table.sort(out)
  return out
]]

T["setup и команды не заводят сочетаний клавиш"] = function()
  open()
  local before = child.lua(MAPS)
  child.setup()
  run("MdCallouts toggle")
  run("MdCallouts toggle")
  run("MdCallouts inspect")
  eq(child.lua(MAPS), before)
end

return T
