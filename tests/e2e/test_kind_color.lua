-- Цвет вида в настройке (#6): у вида есть цвет текста `color = "#rrggbb"`. Верный цвет — цвет текста
-- выноски на экране, и `:colorscheme` его не теряет; вид без цвета — как в #2 (группа MdCallout<Имя>
-- с default = true); неверный цвет или лишний ключ вида — отказ setup с понятным текстом, без меток.
-- Соседи не теряют своих цветов на тех же строках.
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local child = require("exam.child").new()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.boot(10, 40)
      child.o.termguicolors = true
    end,
    post_once = child.stop,
  },
})

local RED, GREEN = 0xff5555, 0x50fa7b

-- Строки буфера: выноска «!» и выноска «?», обычный пункт, строка соседа.
local LINES = { "- ! abc def", "- ? ghi jkl", "- plain item", "neighbour text" }

local function open()
  child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
  child.bo.filetype = "markdown"
end

local function setup(kinds)
  child.lua([[require("md_callouts").setup({ kinds = ... })]], { kinds })
end

-- Предпосылка кейсов с pcall: без неё отказ «нет функции» неотличим от отказа настройки.
local function has_setup()
  eq(child.lua_get([[type(require("md_callouts").setup)]]), "function")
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

-- Цвет ячейки экрана как его видит пользователь: атрибут ячейки (строка, столбец с 1 — позиция
-- в буфере) сравнивается с атрибутами опорных ячеек в своём окне, крашенных группами ExamRef = { fg }
-- и ExamRefDefault = { fg, default = true } (или копией группы, если вместо числа дано её имя).
-- Флаг default входит в атрибут ячейки, хотя на экране не виден (опыт research #6: равный fg,
-- атрибуты 64 и 65), — поэтому опор две. Цвет опоры задаёт тест, не плагин.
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
      vim.cmd("botright split")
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

-- Текст выноски «!» (строка 1, «abc» с байта 4) и «?» (строка 2) на экране.
local function screen_colors(c1, c2)
  return { bang = looks_like(1, 5, c1).same, ask = looks_like(2, 5, c2).same }
end

T["цвет из настройки — цвет текста выноски на экране, у каждого вида свой"] = function()
  open()
  setup({
    ["!"] = { name = "Bang", icon = "B", color = "#ff5555" },
    ["?"] = { name = "Ask", icon = "A", color = "#50FA7B" },
  })
  eq(screen_colors(RED, GREEN), { bang = true, ask = true })
  -- обычный пункт цвета вида не получает
  eq(looks_like(3, 3, RED).same, false)
end

-- Смена темы: :colorscheme сбрасывает группы (`:hi clear`) и шлёт ColorScheme.
local SCHEMES = {
  { "colorscheme habamax", "colorscheme habamax" },
  { "colorscheme default", "colorscheme default" },
  { "highlight clear и ColorScheme", "highlight clear | doautocmd ColorScheme" },
}

for _, s in ipairs(SCHEMES) do
  T["после " .. s[1] .. " цвет из настройки на экране тот же"] = function()
    open()
    setup({
      ["!"] = { name = "Bang", icon = "B", color = "#ff5555" },
      ["?"] = { name = "Ask", icon = "A", color = "#50fa7b" },
    })
    eq(screen_colors(RED, GREEN), { bang = true, ask = true })
    child.cmd(s[2])
    eq(screen_colors(RED, GREEN), { bang = true, ask = true })
    eq({ fg("MdCalloutBang"), fg("MdCalloutAsk") }, { RED, GREEN })
    -- и после второй смены темы подряд
    child.cmd(s[2])
    eq(screen_colors(RED, GREEN), { bang = true, ask = true })
  end
end

T["вид без цвета — как в #2: группа с default = true, заданная пользователем раньше сильнее"] = function()
  child.api.nvim_set_hl(0, "MdCalloutAsk", { fg = 0x123456 })
  open()
  setup({
    ["!"] = { name = "Bang", icon = "B", color = "#ff5555" },
    ["?"] = { name = "Ask", icon = "A" },
  })
  eq(screen_colors(RED, 0x123456), { bang = true, ask = true })
  -- после смены темы вид без цвета снова определён (default = true), вид с цветом — свой цвет
  child.cmd("colorscheme habamax")
  expect.no_equality(next(child.api.nvim_get_hl(0, { name = "MdCalloutAsk", link = false })), nil)
  eq(screen_colors(RED, "MdCalloutAsk"), { bang = true, ask = true })
  eq(fg("MdCalloutAsk") ~= RED, true)
end

T["только цвет у вида по умолчанию: группа и иконка прежние, цвет — заданный"] = function()
  open()
  child.lua([[require("md_callouts").setup()]])
  local before = child.lua([[
    local id = vim.api.nvim_get_namespaces().md_callouts
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, id, { 0, 0 }, { 0, -1 }, { details = true })) do
      if m[4].virt_text then return m[4].virt_text[#m[4].virt_text] end
    end
  ]])
  setup({ ["!"] = { color = "#ff5555" } })
  local after = child.lua([[
    local id = vim.api.nvim_get_namespaces().md_callouts
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, id, { 0, 0 }, { 0, -1 }, { details = true })) do
      if m[4].virt_text then return m[4].virt_text[#m[4].virt_text] end
    end
  ]])
  eq(after, before)
  eq(fg(before[2]), RED)
  eq(looks_like(1, 5, RED).same, true)
end

-- Итог setup зависит только от последней настройки: вид, у которого цвет убрали, — такой же, как
-- после первого setup без цвета (иконка, её группа, связь группы и default, вид на экране).
local function bang_group()
  return child.lua([[
    local id = vim.api.nvim_get_namespaces().md_callouts
    local icon
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, id, { 0, 0 }, { 0, -1 }, { details = true })) do
      if m[4].virt_text then icon = m[4].virt_text[#m[4].virt_text] end
    end
    return { icon = icon, def = icon and vim.api.nvim_get_hl(0, { name = icon[2] }) }
  ]])
end

for _, kind in ipairs({
  { name = "Bang", icon = "B" },
  { name = "Bang" },
  {},
}) do
  T["повторный setup без цвета снимает цвет прошлой настройки: " .. vim.inspect(
    kind,
    { newline = "" }
  )] = function()
    open()
    child.lua([[require("md_callouts").setup()]])
    setup({ ["!"] = kind })
    local fresh = bang_group()
    child.boot(10, 40)
    child.o.termguicolors = true
    open()
    child.lua([[require("md_callouts").setup()]])
    local with = vim.deepcopy(kind)
    with.color = "#ff5555"
    setup({ ["!"] = with })
    setup({ ["!"] = kind })
    eq(bang_group(), fresh)
    eq(looks_like(1, 5, RED).same, false)
  end
end

T["повторный setup с другим цветом — новый цвет"] = function()
  open()
  setup({ ["!"] = { name = "Bang", icon = "B", color = "#ff5555" } })
  setup({ ["!"] = { name = "Bang", icon = "B", color = "#50fa7b" } })
  eq(looks_like(1, 5, GREEN).same, true)
end

-- Неверная запись цвета. Neovim сам принял бы "" (сброс цвета), "NONE", "fg" и имена цветов —
-- поэтому правило «верный цвет» не отдаётся Neovim (опыт research #6).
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

T["неверный цвет — отказ setup с понятным текстом, без меток и без цвета"] = MiniTest.new_set(
  {
    parametrize = vim.tbl_map(function(c)
      return { c }
    end, BAD_COLORS),
  },
  {
    test = function(color)
      has_setup()
      open()
      local res = child.lua(
        [[
      local ok, err = pcall(require("md_callouts").setup, {
        kinds = { ["!"] = { name = "Bang", icon = "B", color = ... } },
      })
      return { ok = ok, err = tostring(err) }
    ]],
        { color }
      )
      eq(res.ok, false)
      for _, part in ipairs({ "md_callouts", "color", vim.inspect(color) }) do
        eq({ part = part, found = res.err:find(part, 1, true) ~= nil, err = res.err }, {
          part = part,
          found = true,
          err = res.err,
        })
      end
      eq(marks(), 0)
      eq(fg("MdCalloutBang"), false)
    end,
  }
)

-- Ключи вида — name, icon, color. Фон и заливку друг не просил (#6): это лишние ключи, как и опечатка.
local EXTRA_KEYS = { "bg", "fill", "background", "colour", "fg", "hl" }

T["лишний ключ вида — отказ setup с именем ключа"] = MiniTest.new_set(
  {
    parametrize = vim.tbl_map(function(k)
      return { k }
    end, EXTRA_KEYS),
  },
  {
    test = function(key)
      has_setup()
      open()
      local res = child.lua(
        [[
      local key = ...
      local kind = { name = "Bang", icon = "B", color = "#ff5555" }
      kind[key] = "#000000"
      local ok, err = pcall(require("md_callouts").setup, { kinds = { ["!"] = kind } })
      return { ok = ok, err = tostring(err) }
    ]],
        { key }
      )
      eq(res.ok, false)
      expect.no_equality(res.err:find("md_callouts", 1, true), nil)
      expect.no_equality(res.err:find(key, 1, true), nil)
      eq(marks(), 0)
    end,
  }
)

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
  setup({
    ["!"] = { name = "Bang", icon = "B", color = "#ff5555" },
    ["?"] = { name = "Ask", icon = "A", color = "#50fa7b" },
  })
  eq(marks() > 0, true)
  eq(cells(), before)
  -- смена темы без группы соседа: сосед переопределяет свою группу сам, мы — только свои
  child.cmd("highlight clear")
  child.api.nvim_set_hl(0, "OtherGroup", { fg = 0x654321, italic = true })
  local others = cells()
  child.cmd("doautocmd ColorScheme")
  eq(cells(), others)
  eq(screen_colors(RED, GREEN), { bang = true, ask = true })
end

return T
