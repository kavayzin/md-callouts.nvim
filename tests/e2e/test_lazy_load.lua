-- Установка через lazy.nvim (#8, критерий 1): плагин грузится по ft = "markdown" внутри FileType
-- первого markdown-буфера, а lazy.nvim после загрузки перезапускает FileType на этом буфере.
-- Порядок — как в lazy.nvim (folke/lazy.nvim, lua/lazy/core/handler/event.lua, loader.lua), без
-- самого lazy.nvim: once-автокоманда FileType → путь плагина в runtimepath → plugin/ → setup(opts),
-- только если в спецификации есть opts (как у lazy.nvim без config) → nvim_exec_autocmds("FileType",
-- { buffer }) (для FileType lazy.nvim не исключает группы).
-- Что нарисовано — по договору ядра (tests/exam/probe.lua): метки — якорь записи символа (К3)
-- и цвет (К4), сырые, повторы видны; иконка — на экране (К3: её рисует окно, в метках её нет).
-- Повторный setup, повторный FileType и :Lazy reload держит ядро: tests/e2e/test_setup.lua (К1).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local ROOT = vim.fn.getcwd()

local T = MiniTest.new_set({ hooks = exam.hooks(child) })

-- Дочерний Neovim без плагина в runtimepath и с загрузчиком в духе lazy.nvim. opts = nil — спецификация
-- без opts: lazy.nvim тогда setup не зовёт.
local function boot(opts)
  child.restart({ "-u", "NONE" })
  child.o.lines, child.o.columns = 24, 80
  child.lua(
    [[
    local root, opts = ...
    package.path = root .. "/tests/?.lua;" .. package.path
    -- К2: обёртки сообщений — до загрузки плагина
    require("exam.probe").watch_messages()
    require("exam.probe").clear_errors()
    _G.__lazy = { loads = 0 }
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("lazy_handler_ft", { clear = true }),
      pattern = "markdown",
      once = true,
      callback = function(ev)
        _G.__lazy.loads = _G.__lazy.loads + 1
        vim.opt.runtimepath:prepend(root)
        for _, f in ipairs(vim.fn.glob(root .. "/plugin/**/*.{vim,lua}", false, true)) do
          vim.cmd.source(f)
        end
        if opts ~= vim.NIL and opts ~= nil then
          -- ошибку config lazy.nvim ловит и пишет уведомлением; здесь она роняет кейс
          require("md_callouts").setup(vim.deepcopy(opts))
        end
        vim.api.nvim_exec_autocmds("FileType", { buffer = ev.buf, modeline = false })
      end,
    })
  ]],
    { ROOT, opts == nil and vim.NIL or opts }
  )
end

-- Буфер markdown в текущем окне; ответ — номер буфера.
local function open(lines)
  return child.lua(
    [[
    vim.cmd("enew")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, ...)
    vim.bo.filetype = "markdown"
    return vim.api.nvim_get_current_buf()
  ]],
    { lines }
  )
end

-- Строки экрана текущего окна (без хвостовых пробелов), по одной на строку буфера.
local function screen(n)
  return child.lua(
    [[
    vim.cmd("redraw!")
    local out = {}
    for r = 1, ... do
      local s = {}
      for c = 1, vim.o.columns do s[#s + 1] = vim.fn.screenstring(r, c) end
      out[r] = (table.concat(s):gsub("%s+$", ""))
    end
    return out
  ]],
    { n }
  )
end

-- Метки нашего namespace: { {строка, байт, байт конца, группа или "якорь"} }.
local function marks(buf)
  return child.lua(
    [[
    local id = vim.api.nvim_get_namespaces().md_callouts
    if not id then return {} end
    local out = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(..., id, 0, -1, { details = true })) do
      out[#out + 1] = { m[2], m[3], m[4].end_col or m[3], m[4].hl_group or "якорь" }
    end
    return out
  ]],
    { buf }
  )
end

-- Строка lazy.nvim из README: первый lua-блок README, который читается как таблица спецификации.
local function readme_spec()
  local text = table.concat(vim.fn.readfile(ROOT .. "/README.md"), "\n")
  for block in text:gmatch("```lua\n(.-)\n```") do
    local chunk = loadstring("return " .. block)
    local ok, spec = pcall(chunk or error)
    if ok and type(spec) == "table" and type(spec[1]) == "string" then
      return spec
    end
  end
  error("README.md: нет lua-блока со спецификацией lazy.nvim", 0)
end

-- Имя главного модуля — как его ищет lazy.nvim (Util.normname в lazy/core/util.lua).
local function normname(name)
  return name
    :lower()
    :gsub("^n?vim%-", "")
    :gsub("%.n?vim$", "")
    :gsub("[%.%-]lua", "")
    :gsub("[^a-z]+", "")
end

T["строка lazy.nvim из README: плагин грузится в FileType первого буфера, первый и следующий окрашены"] = function()
  local spec = readme_spec()
  eq(spec[1], "kavayzin/md-callouts.nvim")
  eq(vim.tbl_contains(type(spec.ft) == "table" and spec.ft or { spec.ft }, "markdown"), true)
  -- решение владельца 7810712403: без setup плагин ничего не делает — строка README несёт opts
  eq(type(spec.opts), "table")
  local main = spec.main or normname(spec[1]:match("[^/]+$"))
  eq(normname(main), normname("md_callouts"))
  boot(spec.opts)
  eq(child.lua_get("_G.__lazy.loads"), 0)
  -- первый буфер: плагин грузится в его FileType; следующий: другой маркер и символ
  for i, doc in ipairs({ { "- ! a", "!", "- ", " a" }, { "1. ? b", "?", "1. ", " b" } }) do
    -- курсор уходит на пустую строку: на своей строке курсора иконка снята по умолчанию (#4)
    local buf = open({ doc[1], "" })
    child.cmd("normal! G")
    eq(child.lua_get("_G.__lazy.loads"), 1)
    -- К3, К4: якорь на записи символа, цвет вида — от маркера до конца строки, по одной метке
    local m = marks(buf)
    table.sort(m, function(x, y)
      return x[4] < y[4]
    end)
    local at = #doc[3]
    eq({ i, #m, m[2] }, { i, 2, { 0, at, at + 1, "якорь" } })
    eq(
      { i, m[1][1], m[1][2], m[1][3], m[1][4]:match("^MdCallout%u%w*$") ~= nil },
      { i, 0, 0, #doc[1], true }
    )
    -- К3: иконка на месте символа рисуется окном, текст на месте
    local line = screen(1)[1]
    local drawn = not line:find(doc[2], 1, true)
      and vim.startswith(line, doc[3])
      and vim.endswith(line, doc[4])
      and #vim.trim(line:sub(#doc[3] + 1, -#doc[4] - 1)) > 0
    eq({ i, line, drawn }, { i, line, true })
  end
end

-- Решение владельца 7810712403: без setup() плагин ничего не рисует и не падает; plugin/ пуст или
-- с одной лёгкой командой без require колец — старт Neovim не тронут. Страж: зелёный, пока правило держится.
T["без setup плагин ничего не рисует, не падает и не грузит свои модули"] = function()
  boot(nil)
  local buf = open({ "- ! a" })
  eq(child.lua_get("_G.__lazy.loads"), 1)
  local loaded = child.lua([[
    local out = {}
    for name in pairs(package.loaded) do
      if name == "md_callouts" or vim.startswith(name, "md_callouts.") then out[#out + 1] = name end
    end
    table.sort(out)
    return out
  ]])
  eq(loaded, {})
  eq(marks(buf), {})
  eq(screen(1), { "- ! a" })
end

return T
