-- Цвет вида в настройке (#6): у вида есть цвет текста `color = "#rrggbb"`. Верный цвет — цвет выноски на
-- экране (текст и иконка), и `:colorscheme` его не теряет; цвет из настройки главнее темы при любом порядке
-- загрузки (решение владельца 7810351446, п. 1: вариант A); вид без цвета — как в #2 (группа
-- MdCallout<имя> с default = true, тема сильнее); неверный цвет или лишний ключ вида — отказ setup с понятным
-- текстом, без меток. Соседи не теряют своих цветов на тех же строках.
-- Договор экрана — К3 и К4 (`tests/exam/probe.lua`): иконку рисует окно (рисование по окну), её видно только на
-- экране; в буфере — якорь записи символа и метка цвета. Иконку тест берёт с экрана, группу — из метки цвета.
-- Быстрый срез — один кейс на правило; полный объём (все темы, все виды повторного setup) — bin/exam.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local function boot()
  child.boot(20, 40)
  child.o.termguicolors = true
end

local T = MiniTest.new_set({
  hooks = {
    pre_case = boot,
    post_case = function()
      child.assert_clean()
    end,
    post_once = child.stop,
  },
})

local RED, GREEN, TEAL = 0xff5555, 0x50fa7b, 0x00a0a0

-- Строки буфера: выноска «!» и выноска «?», обычный пункт, строка соседа.
local LINES = { "- ! abc def", "- ? ghi jkl", "- plain item", "neighbour text" }

local function open()
  child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
  child.bo.filetype = "markdown"
end

local function setup(kinds)
  child.lua([[require("md_callouts").setup({ kinds = ... })]], { kinds })
end

-- Отказ setup: { ok, err }.
local function try(kinds)
  return child.lua(
    [[
    local ok, err = pcall(require("md_callouts").setup, { kinds = ... })
    return { ok = ok, err = tostring(err) }
  ]],
    { kinds }
  )
end

local function marks()
  return child.lua([[
    local id = vim.api.nvim_get_namespaces().md_callouts
    return id and #vim.api.nvim_buf_get_extmarks(0, id, 0, -1, {}) or 0
  ]])
end

local function fg(name)
  return child.lua(
    "return vim.api.nvim_get_hl(0, { name = ..., link = false }).fg or false",
    { name }
  )
end

-- Группа метки цвета строки lnum (К4): метка цвета — в буфере, это договор ядра.
local function color_group(lnum)
  return child.lua(
    [[
    local id = vim.api.nvim_get_namespaces().md_callouts
    if not id then return false end
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, id, { ... - 1, 0 }, { ... - 1, -1 }, { details = true })) do
      if m[4].hl_group then return m[4].hl_group end
    end
    return false
  ]],
    { lnum }
  )
end

-- Цвет ячейки экрана как его видит пользователь: атрибут ячейки (строка, столбец с 1 — позиция в буфере)
-- сравнивается с атрибутами опорных ячеек в своём окне, крашенных группами ExamRef = { fg } и
-- ExamRefDefault = { fg, default = true } (или копией группы, если вместо числа дано её имя). Флаг default
-- входит в атрибут ячейки, хотя на экране не виден (опыт research #6: равный fg, атрибуты 64 и 65), — поэтому
-- опор две. Цвет опоры задаёт тест, не плагин. Ответ: { same, cell } — совпал ли цвет и что в ячейке.
local function looks_like(lnum, col, color)
  return child.lua(
    [[
    local lnum, col, color = ...
    local win = vim.api.nvim_get_current_win()
    local def = type(color) == "string" and vim.api.nvim_get_hl(0, { name = color, link = false }) or { fg = color }
    def.default = nil
    vim.api.nvim_set_hl(0, "ExamRef", def)
    def.default = true
    vim.api.nvim_set_hl(0, "ExamRefDefault", {})
    vim.api.nvim_set_hl(0, "ExamRefDefault", def)
    local ref = _G.__exam_ref
    if not ref or not vim.api.nvim_buf_is_valid(ref) then
      ref = vim.api.nvim_create_buf(false, true)
      _G.__exam_ref = ref
      vim.api.nvim_buf_set_lines(ref, 0, -1, false, { "ref", "ref" })
      local rns = vim.api.nvim_create_namespace("exam_ref")
      vim.api.nvim_buf_set_extmark(ref, rns, 0, 0, { end_col = 3, hl_group = "ExamRef" })
      vim.api.nvim_buf_set_extmark(ref, rns, 1, 0, { end_col = 3, hl_group = "ExamRefDefault" })
      vim.cmd("botright 3split")
      vim.api.nvim_win_set_buf(0, ref)
      vim.api.nvim_set_current_win(win)
    end
    vim.cmd("redraw!")
    local rwin = vim.fn.bufwinid(ref)
    local attr = vim.fn.screenattr
    local p = vim.fn.screenpos(win, lnum, col)
    local cell = attr(p.row, p.col)
    local same = false
    for r = 1, 2 do
      local rp = vim.fn.screenpos(rwin, r, 1)
      same = same or cell == attr(rp.row, rp.col)
    end
    return { same = same, cell = vim.fn.screenstring(p.row, p.col) }
  ]],
    { lnum, col, color }
  )
end

-- Выноска строки lnum на экране (курсор не на ней): иконка на месте символа (столбец 3) и текст (столбец 5)
-- в цвете color. Иконка — ячейка экрана, а не метка (К3: рисование по окну).
local function looks(lnum, color)
  local icon, text = looks_like(lnum, 3, color), looks_like(lnum, 5, color)
  return { icon = icon.cell, icon_colored = icon.same, text_colored = text.same }
end

local function park_cursor()
  child.api.nvim_win_set_cursor(0, { 4, 0 })
end

local BOTH = {
  ["!"] = { name = "Bang", icon = "B", color = "#ff5555" },
  ["?"] = { name = "Ask", icon = "A", color = "#50FA7B" },
}

T["цвет из настройки — цвет иконки и текста выноски на экране, у каждого вида свой"] = function()
  open()
  setup(BOTH)
  park_cursor()
  eq(looks(1, RED), { icon = "B", icon_colored = true, text_colored = true })
  eq(looks(2, GREEN), { icon = "A", icon_colored = true, text_colored = true })
  eq({ fg("MdCalloutBang"), fg("MdCalloutAsk") }, { RED, GREEN })
  -- обычный пункт цвета вида не получает
  eq(looks_like(3, 3, RED).same, false)
end

-- Смена темы: :colorscheme сбрасывает группы (`:hi clear`) и шлёт ColorScheme. Быстрый срез — одна тема.
local SCHEMES = {
  { "colorscheme habamax", "colorscheme habamax" },
  { "colorscheme default", "colorscheme default" },
  { "highlight clear и ColorScheme", "highlight clear | doautocmd ColorScheme" },
}

for i, s in ipairs(SCHEMES) do
  if exam.full or i == 1 then
    T["после " .. s[1] .. " цвет из настройки на экране тот же"] = function()
      open()
      setup(BOTH)
      park_cursor()
      for _ = 1, 2 do -- и после второй смены темы подряд
        child.cmd(s[2])
        eq(looks(1, RED), { icon = "B", icon_colored = true, text_colored = true })
        eq(looks(2, GREEN), { icon = "A", icon_colored = true, text_colored = true })
        eq({ fg("MdCalloutBang"), fg("MdCalloutAsk") }, { RED, GREEN })
      end
    end
  end
end

-- Тема examtheme (каталог colors/ во временном каталоге в runtimepath): `hi clear`, затем свои цвета
-- обеим группам видов — MdCalloutBang синим, MdCalloutAsk бирюзовым.
local THEME = [[
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir .. "/colors", "p")
  vim.fn.writefile({
    "vim.cmd('highlight clear')",
    "vim.g.colors_name = 'examtheme'",
    "vim.api.nvim_set_hl(0, 'MdCalloutBang', { fg = 0x0000ff })",
    "vim.api.nvim_set_hl(0, 'MdCalloutAsk', { fg = 0x00a0a0 })",
  }, dir .. "/colors/examtheme.lua")
  vim.opt.runtimepath:append(dir)
]]

-- Решение владельца 7810351446, п. 1 (вариант A): вид с color определяет свою группу без default и повторяет
-- её на каждом ColorScheme — тема и порядок загрузки цвета из настройки не меняют. Вид без цвета — как в #2:
-- default = true, цвет темы сильнее.
T["цвет из настройки главнее темы при любом порядке загрузки; вид без цвета берёт цвет темы"] = function()
  local kinds = {
    ["!"] = { name = "Bang", icon = "B", color = "#ff5555" },
    ["?"] = { name = "Ask", icon = "A" },
  }
  local got = {}
  for _, order in ipairs({ "тема до setup", "тема после setup" }) do
    if order == "тема после setup" then
      boot()
    end
    child.lua(THEME)
    open()
    if order == "тема до setup" then
      child.cmd("colorscheme examtheme")
      setup(kinds)
    else
      setup(kinds)
      child.cmd("colorscheme examtheme")
    end
    park_cursor()
    got[order] = { bang = fg("MdCalloutBang"), ask = fg("MdCalloutAsk"), screen = looks(1, RED) }
    eq(looks(2, TEAL), { icon = "A", icon_colored = true, text_colored = true })
  end
  local want =
    { bang = RED, ask = TEAL, screen = { icon = "B", icon_colored = true, text_colored = true } }
  eq(got, { ["тема до setup"] = want, ["тема после setup"] = want })
end

T["только цвет у вида по умолчанию: группа и иконка прежние, цвет — заданный"] = function()
  open()
  child.lua([[require("md_callouts").setup()]])
  park_cursor()
  local before = { group = color_group(1), icon = looks_like(1, 3, 0).cell }
  setup({ ["!"] = { color = "#ff5555" } })
  eq({ group = color_group(1), icon = looks_like(1, 3, 0).cell }, before)
  eq(fg(before.group), RED)
  eq(looks(1, RED), { icon = before.icon, icon_colored = true, text_colored = true })
end

-- Итог setup зависит только от последней настройки: вид, у которого цвет убрали, — такой же, как после
-- первого setup без цвета: группа метки цвета, её определение (связь и default) и иконка на экране.
local function bang_state()
  park_cursor()
  local group = color_group(1)
  return {
    group = group,
    def = group and child.api.nvim_get_hl(0, { name = group }) or false,
    icon = looks_like(1, 3, 0).cell,
  }
end

-- Первым — `{}`: только он ловит сброс `nvim_set_hl(g, {})` после связи (опыт research #6), он и в быстром срезе.
local AGAIN = { {}, { name = "Bang", icon = "B" }, { name = "Bang" } }

for i, kind in ipairs(AGAIN) do
  if exam.full or i == 1 then
    T["повторный setup без цвета снимает цвет прошлой настройки: " .. vim.inspect(
      kind,
      { newline = "" }
    )] = function()
      open()
      child.lua([[require("md_callouts").setup()]])
      setup({ ["!"] = kind })
      local fresh = bang_state()
      boot()
      open()
      child.lua([[require("md_callouts").setup()]])
      local with = vim.deepcopy(kind)
      with.color = "#ff5555"
      setup({ ["!"] = with })
      eq(fg(color_group(1)), RED) -- предпосылка: цвет был
      setup({ ["!"] = kind })
      eq(bang_state(), fresh)
      eq(looks_like(1, 5, RED).same, false)
    end
  end
end

T["повторный setup с другим цветом — новый цвет"] = function()
  open()
  setup({ ["!"] = { name = "Bang", icon = "B", color = "#ff5555" } })
  setup({ ["!"] = { name = "Bang", icon = "B", color = "#50fa7b" } })
  park_cursor()
  eq(looks(1, GREEN), { icon = "B", icon_colored = true, text_colored = true })
end

-- Неверная запись цвета (решение владельца 7810351446, п. 3). Neovim сам принял бы "" (сброс цвета), "NONE",
-- "fg" и имена цветов — поэтому правило «верный цвет» не отдаётся Neovim (опыт research #6).
local BAD_COLORS = {
  "#ff55",
  "#f55",
  "#FF555",
  "#ff5555ff",
  "ff5555",
  "#ff555g",
  "##ff5555",
  "# ff5555",
  " #ff5555",
  "#ff5555 ",
  "#ff5555\n",
  "0xff5555",
  "red",
  "Red",
  "NONE",
  "fg",
  "",
  "#ｆｆ５５５５",
  0xff5555,
  true,
  { "#ff5555" },
}

-- Отказ — до первой метки и группы; в конце — предпосылка: тот же вид с верным цветом принят (иначе отказ
-- мог прийти от «лишнего ключа color» ядра без #6, а не от записи цвета).
T["неверный цвет — отказ setup с текстом md_callouts, color и значением; без меток и без цвета"] = function()
  open()
  for _, color in ipairs(BAD_COLORS) do
    local res = try({ ["!"] = { name = "Bang", icon = "B", color = color } })
    local text = {}
    for _, part in ipairs({ "md_callouts", "color", vim.inspect(color) }) do
      text[part] = res.err:find(part, 1, true) ~= nil
    end
    eq({ color = color, ok = res.ok, text = text, marks = marks(), fg = fg("MdCalloutBang") }, {
      color = color,
      ok = false,
      text = { md_callouts = true, color = true, [vim.inspect(color)] = true },
      marks = 0,
      fg = false,
    })
  end
  eq(try({ ["!"] = { name = "Bang", icon = "B", color = "#ff5555" } }).ok, true)
  eq(fg("MdCalloutBang"), RED)
end

-- Ключи вида — name, icon, theme (#2) и color. Фон и заливку друг не просил (#6): это лишние ключи, как и
-- опечатка. В конце — предпосылка: вид без лишнего ключа принят (иначе отказ мог прийти от color).
local EXTRA_KEYS = { "bg", "fill", "background", "colour", "fg", "hl" }

T["лишний ключ вида — отказ setup с именем ключа, без меток"] = function()
  open()
  for _, key in ipairs(EXTRA_KEYS) do
    local kind = { name = "Bang", icon = "B", color = "#ff5555" }
    kind[key] = "#000000"
    local res = try({ ["!"] = kind })
    eq({
      key = key,
      ok = res.ok,
      named = res.err:find(key, 1, true) ~= nil,
      ours = res.err:find("md_callouts", 1, true) ~= nil,
      marks = marks(),
    }, { key = key, ok = false, named = true, ours = true, marks = 0 })
  end
  eq(try({ ["!"] = { name = "Bang", icon = "B", color = "#ff5555" } }).ok, true)
end

T["соседи не теряют своих цветов на тех же строках и после смены темы"] = function()
  open()
  child.lua([[
    vim.api.nvim_set_hl(0, "OtherGroup", { fg = 0xabcdef, bold = true })
    local ns = vim.api.nvim_create_namespace("other_plugin")
    for row = 0, 3 do
      vim.api.nvim_buf_set_extmark(0, ns, row, 0, { end_col = 1, hl_group = "OtherGroup" })
      vim.api.nvim_buf_set_extmark(0, ns, row, 0, { virt_text = { { "<<", "OtherGroup" } }, virt_text_pos = "eol" })
    end
  ]])
  park_cursor()
  local function cells()
    return child.lua([[
      vim.cmd("redraw!")
      local out = {}
      for lnum = 1, 4 do
        local p = vim.fn.screenpos(0, lnum, 1)
        local eol = vim.fn.screenpos(0, lnum, #vim.fn.getline(lnum)).col + 2
        out[#out + 1] = { vim.fn.screenattr(p.row, p.col), vim.fn.screenstring(p.row, eol), vim.fn.screenattr(p.row, eol) }
      end
      return { cells = out, hl = vim.api.nvim_get_hl(0, { name = "OtherGroup" }) }
    ]])
  end
  local before = cells()
  setup(BOTH)
  eq(marks() > 0, true)
  eq(cells(), before)
  -- смена темы без группы соседа: сосед переопределяет свою группу сам, мы — только свои
  child.cmd("highlight clear")
  child.api.nvim_set_hl(0, "OtherGroup", { fg = 0x654321, italic = true })
  local others = cells()
  child.cmd("doautocmd ColorScheme")
  eq(cells(), others)
  eq(looks(1, RED).text_colored and looks(2, GREEN).text_colored, true)
end

return T
