-- Установка через lazy.nvim (#8, критерий 1): плагин грузится по ft = "markdown" внутри FileType
-- первого markdown-буфера, а lazy.nvim после загрузки перезапускает FileType на этом буфере.
-- Порядок — как в lazy.nvim (folke/lazy.nvim, lua/lazy/core/handler/event.lua, loader.lua), без
-- самого lazy.nvim: once-автокоманда FileType → путь плагина в runtimepath → plugin/ → setup(opts)
-- → nvim_exec_autocmds("FileType", { buffer }) (для FileType lazy.nvim не исключает группы).
-- Перезагрузка (:Lazy reload) — deactivate, сброс package.loaded модулей плагина и снова setup.
-- Метки считаются сырыми: проекция exam.probe склеивает дубли.
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local child = require("exam.child").new()

local ROOT = vim.fn.getcwd()

-- Дочерний Neovim без плагина в runtimepath и с загрузчиком в духе lazy.nvim.
-- refire = false — загрузчик, который FileType не перезапускает (vim.pack, свой autocmd).
local function boot(opts, refire)
  child.restart({ "-u", "NONE" })
  child.lua(
    [[
    local root, opts, refire = ...
    package.path = root .. "/tests/?.lua;" .. package.path
    _G.__lazy = { errors = {}, set_extmark = 0, loads = 0 }
    -- счётчик рисования: сколько меток ставится, со всех подписок вместе
    local set = vim.api.nvim_buf_set_extmark
    vim.api.nvim_buf_set_extmark = function(...)
      _G.__lazy.set_extmark = _G.__lazy.set_extmark + 1
      return set(...)
    end
    local function load()
      _G.__lazy.loads = _G.__lazy.loads + 1
      vim.opt.runtimepath:prepend(root)
      for _, f in ipairs(vim.fn.glob(root .. "/plugin/**/*.{vim,lua}", false, true)) do
        vim.cmd.source(f)
      end
      local ok, err = pcall(function()
        require("md_callouts").setup(vim.deepcopy(opts))
      end)
      if not ok then
        table.insert(_G.__lazy.errors, tostring(err))
      end
    end
    _G.__lazy.reload = function()
      local mod = package.loaded.md_callouts
      if mod and mod.deactivate then
        pcall(mod.deactivate)
      end
      for name in pairs(package.loaded) do
        if name == "md_callouts" or vim.startswith(name, "md_callouts.") then
          package.loaded[name] = nil
        end
      end
      load()
    end
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("lazy_handler_ft", { clear = true }),
      pattern = "markdown",
      once = true,
      callback = function(ev)
        load()
        if refire then
          vim.api.nvim_exec_autocmds("FileType", { buffer = ev.buf, modeline = false })
        end
      end,
    })
  ]],
    { ROOT, opts, refire ~= false }
  )
end

local function kinds()
  return { kinds = require("exam.probe").KINDS }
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

local function projection(buf)
  return child.lua([[return require("exam.probe").projection(...)]], { buf })
end

local function raw_count(buf)
  return child.lua(
    [[
    local id = vim.api.nvim_get_namespaces().md_callouts
    return id and #vim.api.nvim_buf_get_extmarks(..., id, 0, -1, {}) or 0
  ]],
    { buf }
  )
end

local function errors()
  return child.lua_get("_G.__lazy.errors")
end

local DOC = { "- ! a", "", "x", "", "- ? b" }
local WANT = { "C:0:!", "C:4:?", "I:0:2:!", "I:4:2:?" }

-- Раскраска сразу, без ожидания: К1 — «к возврату из FileType».
local function expect_painted(buf)
  eq(errors(), {})
  eq(projection(buf), WANT)
  eq(raw_count(buf), #WANT)
end

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

T["первый markdown-буфер, на FileType которого грузится плагин, окрашен без дублей"] = function()
  boot(kinds())
  eq(child.lua_get("_G.__lazy.loads"), 0)
  local buf = open(DOC)
  eq(child.lua_get("_G.__lazy.loads"), 1)
  expect_painted(buf)
end

T["следующие markdown-буферы окрашены, буферы других типов — нет"] = function()
  boot(kinds())
  open(DOC)
  local second = open(DOC)
  expect_painted(second)
  local text = child.lua([[
    vim.cmd("enew")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "- ! a" })
    vim.bo.filetype = "text"
    return vim.api.nvim_get_current_buf()
  ]])
  eq(raw_count(text), 0)
end

T["загрузчик без повторного FileType: первый буфер всё равно окрашен"] = function()
  boot(kinds(), false)
  local buf = open(DOC)
  expect_painted(buf)
end

-- Подписки: автокоманды всех групп и работа рисования на одну правку.
local function footprint(buf)
  return child.lua(
    [[
    local buf = ...
    local autocmds = #vim.api.nvim_get_autocmds({})
    vim.wait(500)
    _G.__lazy.set_extmark = 0
    vim.api.nvim_buf_set_lines(buf, 2, 3, false, { "- ! y" })
    vim.wait(500)
    local calls = _G.__lazy.set_extmark
    vim.api.nvim_buf_set_lines(buf, 2, 3, false, { "x" })
    vim.wait(500)
    return { autocmds = autocmds, calls = calls }
  ]],
    { buf }
  )
end

T["второй setup и перезагрузка lazy.nvim не плодят метки и подписки"] = function()
  boot(kinds())
  local buf = open(DOC)
  expect_painted(buf)
  local once = footprint(buf)
  expect.no_equality(once.calls, 0)

  child.lua([[require("md_callouts").setup(...)]], { kinds() })
  expect_painted(buf)
  eq(footprint(buf), once)

  child.lua("_G.__lazy.reload()")
  expect_painted(buf)
  eq(footprint(buf), once)

  -- после всего правка сходится к раскраске с нуля, по одной метке на место
  child.api.nvim_buf_set_lines(buf, 2, 3, false, { "- ! y" })
  child.lua("vim.wait(500)")
  eq(projection(buf), { "C:0:!", "C:2:!", "C:4:?", "I:0:2:!", "I:2:2:!", "I:4:2:?" })
  eq(raw_count(buf), 6)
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

T["строка lazy.nvim из README: ft = markdown, главный модуль находится, первый буфер окрашен"] = function()
  local spec = readme_spec()
  eq(spec[1], "kavayzin/md-callouts.nvim")
  eq(vim.tbl_contains(type(spec.ft) == "table" and spec.ft or { spec.ft }, "markdown"), true)
  local main = spec.main or normname(spec[1]:match("[^/]+$"))
  eq(normname(main), normname("md_callouts"))
  boot(spec.opts or {})
  local buf = open({ "- ! a" })
  eq(errors(), {})
  local icons = child.lua(
    [[
    local id = vim.api.nvim_get_namespaces().md_callouts
    local out = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(..., id or 0, 0, -1, { details = true })) do
      if m[4].virt_text then
        local vt = m[4].virt_text[#m[4].virt_text]
        out[#out + 1] = { m[2], vt[2] }
      end
    end
    return out
  ]],
    { buf }
  )
  eq(#icons, 1)
  eq(icons[1][1], 0)
  expect.no_equality(tostring(icons[1][2]):match("^MdCallout%u%w*$"), nil)
end

return T
