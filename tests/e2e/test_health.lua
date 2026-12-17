-- #7. :checkhealth md_callouts — OK на верной установке; ошибка с понятным текстом до setup и после
-- отказа настройки; версия Neovim; соседи, которые рисуют на строках выносок. Отчёт — текст буфера
-- checkhealth. Проверка только читает: метки и опции после неё прежние.
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local child = require("exam.child").new()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.boot(24, 120)
    end,
    post_once = child.stop,
  },
})

-- Текст отчёта :checkhealth md_callouts (буфер checkhealth закрывается после чтения).
local function health()
  return child.lua([[
    vim.cmd("checkhealth md_callouts")
    local text
    vim.wait(5000, function()
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(b) and vim.bo[b].filetype == "checkhealth" then
          local t = table.concat(vim.api.nvim_buf_get_lines(b, 0, -1, false), "\n")
          if t:find("\n%- ") then
            text = t
            vim.api.nvim_buf_delete(b, { force = true })
            return true
          end
        end
      end
    end, 20)
    return text or "нет отчёта checkhealth"
  ]])
end

-- Отчёт нашей проверки: не заглушка Neovim «проверки нет».
local function ours(text)
  eq(
    { missing = text:find("No healthcheck found", 1, true) ~= nil, text = text },
    { missing = false, text = text }
  )
  return text
end

local function count(text, what)
  local n = 0
  for _ in text:gmatch(what) do
    n = n + 1
  end
  return n
end

local function check(text, want)
  local got =
    { errors = count(text, "ERROR"), oks = want.oks ~= nil and count(text, "OK") > 0 or nil }
  for _, s in ipairs(want.has or {}) do
    got[s] = text:find(s, 1, true) ~= nil
  end
  local exp = { errors = want.errors, oks = want.oks }
  for _, s in ipairs(want.has or {}) do
    exp[s] = true
  end
  got.text, exp.text = text, text
  eq(got, exp)
end

local function open(lines)
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  child.bo.filetype = "markdown"
end

T["верная установка: OK без ошибок, версия Neovim названа"] = function()
  open({ "- ! a" })
  child.setup()
  local version = child.lua_get(
    "tostring(vim.version().major .. '.' .. vim.version().minor .. '.' .. vim.version().patch)"
  )
  check(ours(health()), { errors = 0, oks = true, has = { version } })
end

T["цвет вида при выключенном termguicolors: предупреждение, при включённом — нет"] = function()
  open({ "- ! a" })
  child.setup({ kinds = { ["!"] = { color = "#ff0000" } } })
  child.o.termguicolors = false
  local text = ours(health())
  check(text, { errors = 0, has = { "WARNING", "termguicolors", "Important" } })
  child.o.termguicolors = true
  text = ours(health())
  check(text, { errors = 0, oks = true })
  eq(text:find("termguicolors", 1, true), nil)
end

T["до setup: ошибка, которая называет setup"] = function()
  open({ "- ! a" })
  check(ours(health()), { errors = 1, has = { "setup" } })
end

T["отказ настройки: ошибка с текстом отказа setup; верный setup после — снова OK"] = function()
  open({ "- ! a" })
  local err = child.lua([[
    local ok, err = pcall(require("md_callouts").setup, { kinds = { ["!"] = { name = "bad name" } } })
    return ok and "" or tostring(err)
  ]])
  expect.no_equality(err, "")
  local text = ours(health())
  check(text, { errors = 1, has = { "name" } })
  -- текст отказа setup без префикса плагина — тот же, что видит пользователь при setup
  local core = err:gsub("^.-md_callouts[^%s]*%s*", "")
  check(text, { errors = 1, has = { core } })
  child.setup()
  check(ours(health()), { errors = 0, oks = true })
end

T["соседи: render-markdown на строках выносок назван; без соседа — не назван"] = function()
  open({ "# Заголовок", "", "- ! купить молоко", "", "конец" })
  child.setup()
  child.api.nvim_win_set_cursor(0, { 5, 0 })
  local plain = ours(health())
  eq(plain:find("render-markdown", 1, true), nil)
  child.lua([[
    vim.opt.rtp:prepend(vim.fn.getcwd() .. "/.deps/render-markdown.nvim")
    vim.cmd("runtime! plugin/render-markdown.lua")
    require("render-markdown").setup({})
    vim.cmd("doautocmd FileType")
    local ns
    vim.wait(3000, function()
      vim.cmd("redraw!")
      ns = vim.api.nvim_get_namespaces()["render-markdown.nvim"]
      return ns and #vim.api.nvim_buf_get_extmarks(0, ns, { 2, 0 }, { 2, -1 }, {}) > 0
    end, 30)
  ]])
  check(ours(health()), { errors = 0, oks = true, has = { "render-markdown" } })
end

T["проверка только читает: метки всех namespace и опции окна прежние"] = function()
  open({ "- ! a", "- ? b" })
  child.setup()
  local SNAP = [[
    local marks = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
      marks[#marks + 1] = vim.inspect(m, { newline = "", indent = "" })
    end
    return { marks = marks, wo = { vim.wo.conceallevel, vim.wo.concealcursor }, tick = vim.b.changedtick }
  ]]
  local before = child.lua(SNAP)
  ours(health())
  eq(child.lua(SNAP), before)
end

return T
