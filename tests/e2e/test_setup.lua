-- Договор setup: набор видов с умолчанием, отказ при неверной настройке, группы подсветки,
-- типы файлов, включение и выключение (#2, «Поведение» и критерий 4).
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local child = require("exam.child").new()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.boot()
    end,
    post_once = child.stop,
  },
})

-- Метки нашего namespace в буфере: { {строка, группа иконки или цвета, текст virt_text} }.
local function marks(buf)
  return child.lua(
    [[
    local id = vim.api.nvim_get_namespaces().md_callouts
    if not id then return {} end
    local out = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(..., id, 0, -1, { details = true })) do
      local d = m[4]
      local vt = d.virt_text and d.virt_text[#d.virt_text]
      out[#out + 1] = { m[2], vt and vt[2] or d.hl_group, vt and vt[1] or "" }
    end
    return out
  ]],
    { buf or 0 }
  )
end

local function icon_rows(buf)
  local rows = {}
  for _, m in ipairs(marks(buf)) do
    if m[3] ~= "" then
      rows[#rows + 1] = m[1]
    end
  end
  table.sort(rows)
  return rows
end

-- Предпосылка кейсов с pcall: без неё отказ «нет функции» неотличим от отказа настройки.
local function has_setup()
  eq(child.lua_get([[type(require("md_callouts").setup)]]), "function")
end

local function open(lines, ft)
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  child.bo.filetype = ft or "markdown"
end

local DEFAULT = { "- & a", "- ? b", "- ! c", "- ~ d", "- @ e", "- $ f", "- % g" }
-- Виды по умолчанию — как list-callouts Obsidian (решение оркестратора 3 по research #2).
local DEFAULT_GROUPS = {
  "MdCalloutNote",
  "MdCalloutQuestion",
  "MdCalloutImportant",
  "MdCalloutMisc",
  "MdCalloutPerson",
  "MdCalloutMoney",
  "MdCalloutPercent",
}

T["без настроек раскрашены семь видов по умолчанию: & Note, ? Question, ! Important, ~ Misc, @ Person, $ Money, % Percent"] = function()
  open(DEFAULT)
  child.lua([[require("md_callouts").setup()]])
  eq(icon_rows(), { 0, 1, 2, 3, 4, 5, 6 })
  local icon_group, color_group = {}, {}
  for _, m in ipairs(marks()) do
    if m[3] ~= "" then
      icon_group[m[1] + 1] = m[2]
      expect.no_equality(child.fn.strdisplaywidth(m[3]:gsub("^%s+", "")), 0)
    else
      color_group[m[1] + 1] = m[2]
    end
  end
  eq(icon_group, DEFAULT_GROUPS)
  eq(color_group, DEFAULT_GROUPS)
end

T["группы видов по умолчанию связаны с группами темы и не затирают заданные темой"] = function()
  child.api.nvim_set_hl(0, "MdCalloutImportant", { fg = 0x123456 })
  open(DEFAULT)
  child.lua([[require("md_callouts").setup()]])
  eq(child.api.nvim_get_hl(0, { name = "MdCalloutImportant" }).fg, 0x123456)
  for _, g in ipairs(DEFAULT_GROUPS) do
    if g ~= "MdCalloutImportant" then
      local link = child.api.nvim_get_hl(0, { name = g }).link
      eq({ g, type(link) }, { g, "string" })
      expect.no_equality(next(child.api.nvim_get_hl(0, { name = link, link = false })), nil)
    end
  end
end

T["буква и цифра — символы своего вида: CommonMark читает их текстом"] = function()
  open({ "- a x", "- 7 y", "- ab z" })
  child.lua([[require("md_callouts").setup({
    kinds = { a = { name = "Alpha", icon = "A" }, ["7"] = { name = "Seven", icon = "7" } },
  })]])
  eq(icon_rows(), { 0, 1 })
end

T["свой вид задаёт символ, имя группы и иконку; новый символ становится выноской"] = function()
  open({ "- ! a", "- = b", "- x c" })
  child.lua([[require("md_callouts").setup({
    kinds = { ["!"] = { name = "Hot", icon = "🔥" }, ["="] = { name = "Same", icon = "≡" } },
  })]])
  eq(icon_rows(), { 0, 1 })
  local by_row = {}
  for _, m in ipairs(marks()) do
    if m[3] ~= "" then
      by_row[m[1]] = m
    end
  end
  eq(by_row[0][2], "MdCalloutHot")
  eq(vim.endswith(by_row[0][3], "🔥"), true)
  eq(by_row[1][2], "MdCalloutSame")
  eq(vim.endswith(by_row[1][3], "≡"), true)
end

T["вид по умолчанию снимается значением false"] = function()
  open({ "- ! a", "- ? b" })
  child.lua([[require("md_callouts").setup({ kinds = { ["!"] = false } })]])
  eq(icon_rows(), { 1 })
end

-- Символы, которые CommonMark читает как разметку, если за ними пробел (опыт research: эталон
-- commonmark.js на 3000 контекстах): * + - > — блок; # — заголовок; _ — линия «- _ _ _»;
-- [ — ссылка «- [ x](y)»; ` — код «- ` x `»; \ — знак экранирования. И не-символы: пусто, пробел,
-- таб, перевод строки, два знака.
local BAD_SYMBOLS =
  { "*", "+", "-", ">", "#", "_", "[", "`", "\\", "", " ", "\t", "\n", "!!", "ab", "1." }

T["неверный символ вида — отказ при setup с понятным текстом и без следа в буфере"] = MiniTest.new_set(
  {
    parametrize = vim.tbl_map(function(s)
      return { s }
    end, BAD_SYMBOLS),
  },
  {
    test = function(sym)
      has_setup()
      -- символ с переводом строки в буфер не положить: тогда только соседняя выноска
      open(sym:find("\n") and { "- ! a" } or { "- ! a", "- " .. sym .. " b" })
      local res = child.lua(
        [[
      local sym = ...
      local ok, err = pcall(require("md_callouts").setup, { kinds = { [sym] = { name = "Bad", icon = "x" } } })
      return { ok = ok, err = tostring(err) }
    ]],
        { sym }
      )
      eq(res.ok, false)
      expect.no_equality(res.err:find("md_callouts", 1, true), nil)
      -- символ в тексте отказа — так, как его пишет vim.inspect
      expect.no_equality(res.err:find(vim.inspect(sym), 1, true), nil)
      eq(marks(), {})
    end,
  }
)

T["вид по умолчанию переопределяется по полям: только иконка — имя и группа прежние"] = function()
  open({ "- ! a" })
  child.lua([[require("md_callouts").setup()]])
  local group = marks()[1][2]
  child.lua([[require("md_callouts").setup({ kinds = { ["!"] = { icon = "X" } } })]])
  local icon = vim.tbl_filter(function(m)
    return m[3] ~= ""
  end, marks())[1]
  eq(icon[2], group)
  eq(vim.endswith(icon[3], "X"), true)
end

-- Новый символ «=» без вида по умолчанию: имя и иконка обязательны.
T["неверная иконка или имя нового вида — отказ при setup"] = MiniTest.new_set(
  {
    parametrize = {
      { { name = "Bad", icon = "" }, "icon" },
      { { name = "Bad", icon = "abc" }, "icon" },
      { { name = "Bad", icon = 1 }, "icon" },
      { { name = "", icon = "x" }, "name" },
      { { name = "bad name", icon = "x" }, "name" },
      { { icon = "x" }, "name" },
      { { name = "Bad" }, "icon" },
    },
  },
  {
    test = function(kind, field)
      has_setup()
      local res = child.lua(
        [[
      local ok, err = pcall(require("md_callouts").setup, { kinds = { ["="] = ... } })
      return { ok = ok, err = tostring(err) }
    ]],
        { kind }
      )
      eq(res.ok, false)
      expect.no_equality(res.err:find("md_callouts", 1, true), nil)
      expect.no_equality(res.err:find(field, 1, true), nil)
    end,
  }
)

T["группы подсветки ставятся с default = true: тема пользователя сильнее, :colorscheme их не теряет"] = function()
  child.api.nvim_set_hl(0, "MdCalloutBang", { fg = 0x123456 })
  open({ "- ! a" })
  child.setup()
  eq(child.api.nvim_get_hl(0, { name = "MdCalloutBang" }).fg, 0x123456)
  expect.no_equality(next(child.api.nvim_get_hl(0, { name = "MdCalloutAsk", link = false })), nil)
  child.cmd("highlight clear")
  child.cmd("doautocmd ColorScheme")
  expect.no_equality(next(child.api.nvim_get_hl(0, { name = "MdCalloutAsk", link = false })), nil)
end

T["повторный setup не удваивает метки"] = function()
  open({ "- ! a", "- ? b" })
  child.setup()
  local once = #marks()
  child.setup()
  eq(#marks(), once)
  expect.no_equality(once, 0)
end

T["буферы других типов не трогаются; opts.filetypes расширяет набор"] = function()
  open({ "- ! a" }, "text")
  child.setup()
  eq(marks(), {})
  child.setup({ filetypes = { "markdown", "text" } })
  child.bo.filetype = "text"
  eq(icon_rows(), { 0 })
end

T["setup раскрашивает буферы, открытые до него (ленивая загрузка)"] = function()
  open({ "- ! a" })
  child.cmd("vsplit | enew")
  open({ "x", "- ? b" })
  child.setup()
  eq(icon_rows(), { 1 })
  eq(icon_rows(1), { 0 })
end

T["disable снимает все свои метки и перестаёт следить, enable возвращает"] = function()
  open({ "- ! a" })
  child.setup()
  eq(icon_rows(), { 0 })
  child.lua([[require("md_callouts").disable()]])
  eq(marks(), {})
  child.api.nvim_buf_set_lines(0, 1, 1, false, { "- ? b" })
  -- К5: правка после disable не раскрашивается и через задержку сходимости (ждёт родитель: дочерний
  -- Neovim тем временем простаивает в своём цикле и выполняет отложенное)
  vim.uv.sleep(require("exam.probe").SETTLE_MS)
  eq(marks(), {})
  child.lua([[require("md_callouts").enable()]])
  eq(icon_rows(), { 0, 1 })
end

return T
