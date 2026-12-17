-- #7. Команда пользователя :MdCallouts — включить, выключить, переключить. Это тот же путь, что
-- enable() и disable() договора К6 #2: одно состояние, второго пути нет. Решения владельца 7810711940:
-- подкоманды enable, disable, toggle, inspect и Tab; range — только у inspect, остальные его отклоняют
-- с текстом; до setup() команды нет. Плагин сам не заводит сочетаний клавиш.
-- Договор ядра (tests/exam/probe.lua): иконку рисует окно (К3) — её видно только на экране; в файле —
-- якорь записи символа и метка цвета. Метки считаются сырыми рядом с проекцией: дубль виден.
-- Ошибки и предупреждения плагина роняют кейс (К2, exam.hooks); ошибка, которую кейс вызвал сам
-- неверной командой, снимается этим кейсом после сверки её текста.
-- Быстрый срез (bin/check) — по кейсу на правило; полный объём — bin/exam (exam.full).
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local exam = require("exam.child")
local probe = require("exam.probe")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child, "case") })

local LINES = { "- ! купить молоко", "- обычный пункт", "- ? вопрос" }

local function open(lines)
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines or LINES)
  child.bo.filetype = "markdown"
end

-- Сырые метки нашего namespace в текущем буфере: число и проекция договора К3/К4.
local RAW = [[
  local buf = ... or 0
  local id = vim.api.nvim_get_namespaces().md_callouts
  local n = id and #vim.api.nvim_buf_get_extmarks(buf, id, 0, -1, {}) or 0
  return { count = n, projection = n > 0 and require("exam.probe").projection(buf) or {} }
]]

local function ours()
  return child.lua(RAW)
end

-- Метки буфера равны раскраске того же текста с нуля в новом буфере (К1, К6: enable раскрашивает
-- к возврату — ждать не нужно).
local function painted()
  local res = child.lua(
    [[
    local raw = loadstring(...)
    local probe = require("exam.probe")
    local buf = probe.open(vim.api.nvim_buf_get_lines(0, 0, -1, false))
    local want = raw(buf)
    vim.api.nvim_buf_delete(buf, { force = true })
    return { got = raw(0), want = want }
  ]],
    { RAW }
  )
  expect.no_equality(res.want.count, 0)
  eq(res.got, res.want)
end

-- Отрицательное ожидание: за задержку сходимости К5 ничего не нарисовано (ждёт родитель — дочерний
-- Neovim тем временем выполняет отложенное).
local function stays_empty()
  vim.uv.sleep(probe.SETTLE_MS)
  eq(ours(), { count = 0, projection = {} })
end

-- Ячейка экрана на месте символа первой строки (байт 2): иконка вида «!» экзамена — «B» (К3).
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

-- Ошибка команды, которую кейс вызвал сам: её текст; ошибка снимается (К2 сверяет остальное).
local function refused(cmd)
  local err = child.lua(
    [[
    local ok, err = pcall(vim.cmd, ...)
    require("exam.probe").clear_errors()
    return ok and "" or tostring(err)
  ]],
    { cmd }
  )
  expect.no_equality(err, "")
  return err
end

local function mentions(text, words)
  local got, want = { text = text }, { text = text }
  for _, w in ipairs(words) do
    got[w], want[w] = text:find(w, 1, true) ~= nil, true
  end
  eq(got, want)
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

T["до setup команды нет; после setup Tab дополняет подкоманды; сочетаний клавиш плагин не заводит"] = function()
  open()
  eq(child.fn.exists(":MdCallouts"), 0)
  local maps = child.lua(MAPS)
  child.setup()
  eq(child.fn.exists(":MdCallouts"), 2)
  local got = child.fn.getcompletion("MdCallouts ", "cmdline")
  table.sort(got)
  eq(got, { "disable", "enable", "inspect", "toggle" })
  eq(child.fn.getcompletion("MdCallouts t", "cmdline"), { "toggle" })
  run("MdCallouts toggle")
  run("MdCallouts toggle")
  run("MdCallouts inspect")
  eq(child.lua(MAPS), maps)
end

T[":MdCallouts disable снимает метки и иконку с экрана, правка после не рисует; enable возвращает раскраску с нуля"] = function()
  open()
  child.setup()
  eq(symbol_cell(), "B")
  run("MdCallouts disable")
  eq(ours(), { count = 0, projection = {} })
  eq(symbol_cell(), "!")
  child.api.nvim_buf_set_lines(0, 1, 2, false, { "- & теперь выноска" })
  stays_empty()
  eq(symbol_cell(), "!")
  run("MdCallouts enable")
  painted()
  eq(symbol_cell(), "B")
end

T[":MdCallouts toggle переключает то же состояние, что enable() и disable()"] = function()
  open()
  child.setup()
  child.lua([[require("md_callouts").disable()]])
  run("MdCallouts toggle")
  painted()
  run("MdCallouts toggle")
  eq(ours(), { count = 0, projection = {} })
  child.lua([[require("md_callouts").enable()]])
  painted()
  if not exam.full then
    return
  end
  run("MdCallouts disable")
  run("MdCallouts toggle")
  painted()
  child.lua([[require("md_callouts").disable()]])
  run("MdCallouts toggle")
  painted()
end

-- Живые подписки плагина на правки (on_lines и on_bytes, которые не отцепились), как в test_setup:
-- число вызовов на одну правку. Обёртка — до setup.
local SUBS = [[
  local api = vim.api
  local function from_plugin()
    for level = 3, 60 do
      local info = debug.getinfo(level, "S")
      if not info then return false end
      if info.source:find("/lua/md_callouts/", 1, true) then return true end
    end
    return false
  end
  _G.__subs = 0
  local attach = api.nvim_buf_attach
  api.nvim_buf_attach = function(buf, send, opts)
    if type(opts) == "table" and from_plugin() then
      for _, key in ipairs({ "on_lines", "on_bytes" }) do
        local f = opts[key]
        if f then
          opts[key] = function(...)
            local r = f(...)
            if r ~= true then _G.__subs = _G.__subs + 1 end
            return r
          end
        end
      end
    end
    return attach(buf, send, opts)
  end
]]

local function subs_per_edit(text)
  child.lua("_G.__subs = 0")
  child.api.nvim_buf_set_lines(0, 1, 2, false, { text })
  vim.uv.sleep(probe.SETTLE_MS)
  painted()
  return child.lua_get("_G.__subs")
end

T["повторные enable и toggle не копят метки и подписки: после disable правка ничего не рисует"] = function()
  open()
  if exam.full then
    child.lua(SUBS)
  end
  child.setup()
  local base = exam.full and subs_per_edit("- & правка") or nil
  run("MdCallouts enable")
  run("MdCallouts enable")
  painted()
  run("MdCallouts toggle")
  run("MdCallouts toggle")
  painted()
  -- подписок столько же, сколько после одного setup, а после disable правка не рисует (полный объём;
  -- быстрый срез держит «не рисует» кейсом «:MdCallouts disable»)
  if not exam.full then
    return
  end
  eq(subs_per_edit("- ? правка"), base)
  run("MdCallouts disable")
  child.api.nvim_buf_set_lines(0, 1, 2, false, { "- % ещё правка" })
  stays_empty()
end

T["неизвестная подкоманда и range не у inspect — ошибка с текстом, состояние прежнее"] = function()
  open()
  child.setup()
  local before = ours()
  mentions(
    refused("MdCallouts frobnicate"),
    { "md_callouts", "frobnicate", "enable", "disable", "toggle", "inspect" }
  )
  eq(ours(), before)
  -- решение владельца 7810711940, п. 1: range — только у inspect
  local subs = exam.full and { "enable", "disable", "toggle" } or { "disable" }
  for _, sub in ipairs(subs) do
    mentions(refused("2MdCallouts " .. sub), { "md_callouts", sub })
    eq({ sub, ours() }, { sub, before })
  end
  eq(symbol_cell(), "B")
end

return T
