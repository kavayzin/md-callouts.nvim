-- #7. :checkhealth md_callouts — OK на верной установке; ошибка с понятным текстом до setup и после
-- отказа настройки; версия Neovim; соседи, которые рисуют на строках выносок. Отчёт — текст буфера
-- checkhealth (туда, куда его просили: в :messages плагин не пишет, К2 сверяют exam.hooks).
-- Решения владельца 7810711940: до setup — «setup не вызван» (п. 2); неверный повторный setup после
-- верного — прежняя настройка работает, а checkhealth показывает ошибку последнего вызова (п. 4).
-- Проверка только читает: метки и опции после неё прежние.
-- Быстрый срез (bin/check) — по кейсу на правило; полный объём — bin/exam (exam.full).
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child, "case") })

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

local SNAP = [[
  local marks = {}
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
    marks[#marks + 1] = vim.inspect(m, { newline = "", indent = "" })
  end
  return { marks = marks, wo = { vim.wo.conceallevel, vim.wo.concealcursor }, tick = vim.b.changedtick }
]]

T["до setup: ошибка «setup не вызван»"] = function()
  open({ "- ! a" })
  check(ours(health()), { errors = 1, has = { "setup не вызван" } })
end

-- Отказ setup: текст отказа без префикса плагина — тот же, что видит пользователь при setup.
local BAD = [[
  local ok, err = pcall(require("md_callouts").setup, { kinds = { ["!"] = { name = "bad name" } } })
  return ok and "" or tostring(err)
]]

local function refusal_core(err)
  expect.no_equality(err, "")
  return (err:gsub("^.-md_callouts[^%s]*%s*", ""))
end

T["отказ настройки: ошибка с текстом отказа; верный setup — OK; неверный после верного — прежняя настройка рисует, ошибка последнего вызова"] = function()
  open({ "- ! a" })
  local core = refusal_core(child.lua(BAD))
  check(ours(health()), { errors = 1, has = { "name", core } })
  child.setup()
  check(ours(health()), { errors = 0, oks = true })
  -- решение владельца п. 4: прежняя настройка работает — метки и иконка на месте, правка рисуется
  local before = child.lua(SNAP)
  eq(refusal_core(child.lua(BAD)), core)
  eq(child.lua(SNAP), before)
  check(ours(health()), { errors = 1, has = { core } })
  if not exam.full then
    return
  end
  child.api.nvim_buf_set_lines(0, 1, 1, false, { "- ? после отказа" })
  vim.uv.sleep(require("exam.probe").SETTLE_MS)
  local rows = child.lua([[
    local rows = {}
    for _, s in ipairs(require("exam.probe").projection(0)) do
      local r = s:match("^C:(%d+):")
      if r then rows[#rows + 1] = tonumber(r) end
    end
    return rows
  ]])
  eq(rows, { 0, 1 })
end

-- Верная установка и соседи. Соседи: быстрый срез — синтетический namespace на строке выноски и на обычной строке; полный —
-- ещё и настоящий render-markdown.
T["верная установка: OK без ошибок, версия Neovim названа, только чтение; соседи на строках выносок названы, на других — нет"] = function()
  open({ "# Заголовок", "", "- ! купить молоко", "", "конец" })
  child.setup()
  local version = child.lua_get(
    "tostring(vim.version().major .. '.' .. vim.version().minor .. '.' .. vim.version().patch)"
  )
  local before = child.lua(SNAP)
  check(ours(health()), { errors = 0, oks = true, has = { version } })
  eq(child.lua(SNAP), before)
  child.lua([[
    local far = vim.api.nvim_create_namespace("exam_far_plugin")
    vim.api.nvim_buf_set_extmark(0, far, 4, 0, { end_col = 1, hl_group = "Comment" })
  ]])
  local plain = ours(health())
  eq(plain:find("exam_far_plugin", 1, true), nil)
  child.lua([[
    local near = vim.api.nvim_create_namespace("exam_near_plugin")
    vim.api.nvim_buf_set_extmark(0, near, 2, 0, { end_col = 1, hl_group = "Comment" })
  ]])
  local near = ours(health())
  check(near, { errors = 0, oks = true, has = { "exam_near_plugin" } })
  eq(near:find("exam_far_plugin", 1, true), nil)
  if not exam.full then
    return
  end
  child.api.nvim_win_set_cursor(0, { 5, 0 })
  eq(near:find("render-markdown", 1, true), nil)
  child.lua([[
    vim.opt.rtp:prepend(vim.fn.getcwd() .. "/.deps/render-markdown.nvim")
    vim.cmd("runtime! plugin/render-markdown.lua")
    require("render-markdown").setup({ debounce = 0 })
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

return T
