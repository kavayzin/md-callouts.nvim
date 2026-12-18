-- Договор setup: набор видов с умолчанием, отказ при неверной настройке, группы подсветки,
-- типы файлов, повторная установка, включение и выключение (#2, «Поведение» и критерий 4).
-- Символ вида — слово без пробелов (решение владельца 7809742004): знаки разметки, составные символы
-- и буквы — законные символы; в документе их пишут с косой там, где без неё markdown читает иначе.
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local exam = require("exam.child")
local probe = require("exam.probe")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child, "case") })

-- Метки нашего namespace в буфере: { {строка, группа цвета или "якорь", байт, байт конца} }.
local function marks(buf)
  return child.lua(
    [[
    local id = vim.api.nvim_get_namespaces().md_callouts
    if not id then return {} end
    local out = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(..., id, 0, -1, { details = true })) do
      out[#out + 1] = { m[2], m[4].hl_group or "якорь", m[3], m[4].end_col }
    end
    return out
  ]],
    { buf or 0 }
  )
end

-- Строки якорей символа (К3) — строки выносок.
local function callout_rows(buf)
  local rows = {}
  for _, m in ipairs(marks(buf)) do
    if m[2] == "якорь" then
      rows[#rows + 1] = m[1]
    end
  end
  table.sort(rows)
  return rows
end

-- Группа цвета строки маркера: { [строка] = группа }.
local function color_groups(buf)
  local out = {}
  for _, m in ipairs(marks(buf)) do
    if m[2] ~= "якорь" then
      out[m[1] + 1] = m[2]
    end
  end
  return out
end

-- Ячейки экрана, начиная с ячейки байта col (строка с 1, байт с 0), — n штук подряд.
local function cell(lnum, col, n)
  return child.lua(
    [[
    local lnum, col, n = ...
    vim.cmd("redraw!")
    local p = vim.fn.screenpos(0, lnum, col + 1)
    local s = {}
    for c = p.col, p.col + n - 1 do s[#s + 1] = vim.fn.screenstring(p.row, c) end
    return table.concat(s)
  ]],
    { lnum, col, n or 1 }
  )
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
  child.lua([[require("md_callouts").setup({ reveal = { cursor_line = false, modes = {} } })]])
  eq(callout_rows(), { 0, 1, 2, 3, 4, 5, 6 })
  eq(color_groups(), DEFAULT_GROUPS)
  -- иконка нарисована: в зазоре и на месте символа — не символ и не пустота, текст на месте
  for i, l in ipairs(DEFAULT) do
    local c = cell(i, 1, 4)
    local drawn = not c:find(l:sub(3, 3), 1, true)
      and vim.trim(c) ~= ""
      and vim.endswith(c, " " .. l:sub(5, 5))
    eq({ line = i, cells = c, drawn = drawn }, { line = i, cells = c, drawn = true })
  end
end

T["группы видов по умолчанию связаны с группами темы, не равны Normal и не затирают заданные темой"] = function()
  child.api.nvim_set_hl(0, "MdCalloutImportant", { fg = 0x123456 })
  open(DEFAULT)
  child.lua([[require("md_callouts").setup({ reveal = { cursor_line = false, modes = {} } })]])
  eq(child.api.nvim_get_hl(0, { name = "MdCalloutImportant" }).fg, 0x123456)
  local normal = child.api.nvim_get_hl(0, { name = "Normal", link = false })
  for _, g in ipairs(DEFAULT_GROUPS) do
    if g ~= "MdCalloutImportant" then
      local link = child.api.nvim_get_hl(0, { name = g }).link
      eq({ g, type(link) }, { g, "string" })
      -- Н10: группа, связанная с Normal или пустой группой, не красит — плагин «без цвета»
      local def = child.api.nvim_get_hl(0, { name = g, link = false })
      eq(
        { group = g, colored = def.fg ~= nil and def.fg ~= normal.fg },
        { group = g, colored = true }
      )
    end
  end
end

T["буква, цифра и слово из букв — символы своих видов"] = function()
  open({ "- a x", "- 7 y", "- ab z", "- abc w" })
  child.lua([[require("md_callouts").setup({
    kinds = {
      a = { name = "Alpha", icon = "A" },
      ["7"] = { name = "Seven", icon = "7" },
      ab = { name = "Ab", icon = "B" },
    },
  })]])
  eq(callout_rows(), { 0, 1, 2 })
end

T["свой вид задаёт символ, имя группы и иконку; новый символ становится выноской"] = function()
  open({ "- ! a", "- = b", "- x c" })
  child.lua([[require("md_callouts").setup({
    reveal = { cursor_line = false, modes = {} },
    kinds = { ["!"] = { name = "Hot", icon = "🔥" }, ["="] = { name = "Same", icon = "≡" } },
  })]])
  eq(callout_rows(), { 0, 1 })
  local groups = color_groups()
  eq({ groups[1], groups[2] }, { "MdCalloutHot", "MdCalloutSame" })
  -- 🔥 шириной 2 при символе в одну ячейку занимает зазор и символ (решение оркестратора 1)
  eq(cell(1, 1), "🔥")
  eq(cell(2, 2), "≡")
end

T["вид по умолчанию снимается значением false"] = function()
  open({ "- ! a", "- ? b" })
  child.lua([[require("md_callouts").setup({ kinds = { ["!"] = false } })]])
  eq(callout_rows(), { 1 })
end

-- Символ — слово без пробелов (решение владельца 7809742004). Не символ: пустое слово, пробел, таб,
-- перевод строки и возврат каретки внутри, не строка.
local BAD_SYMBOLS = { "", " ", "\t", "\n", "\r", "a b", "!\t", " !", "!! " }

T["неверный символ вида — отказ при setup с понятным текстом и без следа в буфере"] = MiniTest.new_set(
  {
    parametrize = vim.tbl_map(function(s)
      return { s }
    end, BAD_SYMBOLS),
  },
  {
    test = function(sym)
      has_setup()
      open({ "- ! a" })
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

T["символ вида — не строка: отказ при setup"] = function()
  has_setup()
  open({ "- ! a" })
  local res = child.lua([[
    local ok, err = pcall(require("md_callouts").setup, { kinds = { [1] = { name = "Bad", icon = "x" } } })
    return { ok = ok, err = tostring(err) }
  ]])
  eq(res.ok, false)
  expect.no_equality(res.err:find("md_callouts", 1, true), nil)
  eq(marks(), {})
end

-- Знаки, которые markdown без косой читает разметкой, составные и из трёх знаков, сама косая —
-- законные символы: в документе их пишут с косой перед каждым знаком пунктуации (`\+`, `1\.`).
local GOOD_SYMBOLS = {
  { "*", "\\*" },
  { "+", "\\+" },
  { "-", "\\-" },
  { ">", "\\>" },
  { "#", "\\#" },
  { "_", "\\_" },
  { "[", "\\[" },
  { "`", "\\`" },
  { "\\", "\\\\" },
  { "!!", "!!" },
  { "->", "->" },
  { "<->", "<->" },
  { "1.", "1\\." },
  { "ab", "ab" },
}

T["знак разметки, составной символ и косая — законные символы; запись с косой — выноска своего вида"] = MiniTest.new_set(
  { parametrize = GOOD_SYMBOLS },
  {
    test = function(sym, written)
      open({ "- " .. written .. " b", "- ! c" })
      child.lua(
        [[
        local sym = ...
        require("md_callouts").setup({ kinds = { [sym] = { name = "Good", icon = "G" } } })
      ]],
        { sym }
      )
      eq(callout_rows(), { 0, 1 })
      eq(color_groups()[1], "MdCalloutGood")
    end,
  }
)

T["вид по умолчанию переопределяется по полям: только иконка — имя и группа прежние"] = function()
  open({ "- ! a" })
  child.lua([[require("md_callouts").setup({ reveal = { cursor_line = false, modes = {} } })]])
  local group = color_groups()[1]
  child.lua(
    [[require("md_callouts").setup({ kinds = { ["!"] = { icon = "X" } }, reveal = { cursor_line = false, modes = {} } })]]
  )
  eq(color_groups()[1], group)
  eq(cell(1, 2), "X")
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

-- Счётчики работы плагина на одну правку: живые подписки на правки (вызовы on_lines и on_bytes,
-- которые не отцепились — находка Э-7), вызовы API меток в его namespace (кроме ephemeral),
-- рисование по окну (ephemeral-метки из кода плагина за один redraw! — находка Э-7), автокоманды,
-- метки. Обёртки ставятся до загрузки плагина.
local COUNT = [[
  local api = vim.api
  local function ours(ns) return ns == api.nvim_get_namespaces().md_callouts end
  local function from_plugin()
    for level = 3, 60 do
      local info = debug.getinfo(level, "S")
      if not info then return false end
      if info.source:find("/lua/md_callouts/", 1, true) then return true end
    end
    return false
  end
  _G.__calls, _G.__subs, _G.__draws = 0, 0, 0
  local attach = api.nvim_buf_attach
  api.nvim_buf_attach = function(buf, send, opts)
    -- подписки плагина (tree-sitter тоже цепляет on_bytes — его не считаем)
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
  for _, f in ipairs({ "nvim_buf_set_extmark", "nvim_buf_clear_namespace", "nvim_buf_del_extmark" }) do
    local orig = api[f]
    api[f] = function(buf, ns, ...)
      local opts = select(f == "nvim_buf_set_extmark" and 3 or 9, ...)
      if type(opts) == "table" and opts.ephemeral then
        if from_plugin() then _G.__draws = _G.__draws + 1 end
      elseif ours(ns) then
        _G.__calls = _G.__calls + 1
      end
      return orig(buf, ns, ...)
    end
  end
]]

-- Одна и та же правка вне выносок — в текущем буфере и в буфере без окна (_G.__hidden); ответ —
-- автокоманды, метки, подписки и вызовы API меток за правку, рисование по окну за один кадр.
local function work(k)
  local before = child.lua([[
    local ns = vim.api.nvim_get_namespaces().md_callouts
    _G.__calls, _G.__subs = 0, 0
    return { au = #vim.api.nvim_get_autocmds({}), marks = #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}),
      hidden_marks = #vim.api.nvim_buf_get_extmarks(_G.__hidden, ns, 0, -1, {}) }
  ]])
  child.api.nvim_buf_set_lines(0, 2, 3, false, { ("текст %d"):format(k % 2) })
  child.lua(
    "vim.api.nvim_buf_set_lines(_G.__hidden, 1, 2, false, { ... })",
    { ("текст %d"):format(k % 2) }
  )
  vim.uv.sleep(probe.SETTLE_MS)
  before.calls = child.lua_get("_G.__calls")
  before.subs = child.lua_get("_G.__subs")
  before.draws = child.lua("_G.__draws = 0; vim.cmd('redraw!'); return _G.__draws")
  return before
end

T["повторный setup, повторный FileType и модуль, созданный заново (:Lazy reload), не добавляют работы"] = function()
  child.lua(COUNT)
  open({ "- ! a", "- ? b", "текст 1" })
  -- буфер markdown без окна: его правки — тоже работа плагина (находка Э-7)
  child.lua([[
    _G.__hidden = vim.api.nvim_create_buf(true, true)
    vim.api.nvim_buf_set_lines(_G.__hidden, 0, -1, false, { "- & скрытый", "текст 1" })
    vim.bo[_G.__hidden].filetype = "markdown"
  ]])
  child.setup()
  local base = work(0)
  expect.no_equality(base.marks, 0)
  expect.no_equality(base.hidden_marks, 0)
  expect.no_equality(base.calls, 0)
  expect.no_equality(base.draws, 0)
  -- одна подписка на буфер: текущий и без окна
  eq(base.subs, 2)
  -- lazy.nvim зовёт setup внутри FileType первого буфера и запускает FileType на нём ещё раз
  child.cmd("doautocmd FileType markdown")
  child.cmd("doautocmd FileType markdown")
  eq({ "FileType ×2", work(1) }, { "FileType ×2", base })
  child.setup()
  eq({ "второй setup", work(0) }, { "второй setup", base })
  -- :Lazy reload: модуль создаётся заново поверх живых подписок прежнего
  child.lua([[
    for name in pairs(package.loaded) do
      if name == "md_callouts" or name:find("^md_callouts%.") then package.loaded[name] = nil end
    end
  ]])
  child.setup()
  eq({ "модуль заново", work(1) }, { "модуль заново", base })
  child.cmd("doautocmd FileType markdown")
  eq(
    { "модуль заново и FileType", work(0) },
    { "модуль заново и FileType", base }
  )
end

T["буферы других типов не трогаются; opts.filetypes расширяет набор"] = function()
  open({ "- ! a" }, "text")
  child.setup()
  eq(marks(), {})
  child.setup({ filetypes = { "markdown", "text" } })
  child.bo.filetype = "text"
  eq(callout_rows(), { 0 })
end

T["setup раскрашивает буферы, открытые до него (ленивая загрузка)"] = function()
  open({ "- ! a" })
  child.cmd("vsplit | enew")
  open({ "x", "- ? b" })
  child.setup()
  eq(callout_rows(), { 1 })
  eq(callout_rows(1), { 0 })
end

-- На экране нет ни одной нашей ячейки (находка Э-3): текст каждой строки каждого окна — сама строка
-- (в этих окнах нет скрытия, переноса и чужих меток), и ни одна ячейка не в цвете наших групп
-- (у каждой свой цвет; эталон — виртуальный текст и текст буфера с одной группой). Ответ — список
-- нарушений.
local OURS_ON_SCREEN = [[
  local api = vim.api
  local groups, i = {}, 0
  for _, k in pairs(require("exam.probe").KINDS) do
    i = i + 1
    groups[i] = "MdCallout" .. k.name
    api.nvim_set_hl(0, groups[i], { fg = 0x102030 + i * 0x0b0a09, bg = 0xfedcba })
  end
  vim.cmd("redraw!")
  local out, grid = {}, {}
  for r = 1, vim.o.lines - 2 do
    grid[r] = {}
    for c = 1, vim.o.columns do grid[r][c] = vim.fn.screenattr(r, c) end
  end
  for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
    local buf = api.nvim_win_get_buf(win)
    for lnum, line in ipairs(api.nvim_buf_get_lines(buf, 0, -1, false)) do
      local p = vim.fn.screenpos(win, lnum, 1)
      if p.row > 0 then
        local s = {}
        for c = p.col, p.col + vim.fn.strdisplaywidth(line) - 1 do s[#s + 1] = vim.fn.screenstring(p.row, c) end
        if table.concat(s) ~= line then
          out[#out + 1] = ("окно %d, строка %d: %q вместо %q"):format(win, lnum, table.concat(s), line)
        end
      end
    end
  end
  -- эталонные ячейки наших групп: виртуальный текст (иконка) и текст буфера (цвет) в плавающем окне
  local b = api.nvim_create_buf(false, true)
  api.nvim_buf_set_lines(b, 0, -1, false, { string.rep("x", #groups) })
  local ns = api.nvim_create_namespace("exam_ref")
  local chunks = {}
  for k, g in ipairs(groups) do chunks[k] = { "x", g } end
  local w = api.nvim_open_win(b, false,
    { relative = "editor", row = 0, col = 0, width = #groups, height = 2, style = "minimal" })
  vim.wo[w].winhighlight = "NormalFloat:Normal"
  local ref = {}
  api.nvim_buf_set_extmark(b, ns, 0, 0, { virt_text = chunks, virt_text_pos = "overlay" })
  vim.cmd("redraw!")
  for k = 1, #groups do ref[vim.fn.screenattr(1, k)] = groups[k] .. " (иконка)" end
  api.nvim_buf_clear_namespace(b, ns, 0, -1)
  for k, g in ipairs(groups) do
    api.nvim_buf_set_extmark(b, ns, 0, k - 1, { end_col = k, hl_group = g, priority = 50 })
  end
  vim.cmd("redraw!")
  for k = 1, #groups do ref[vim.fn.screenattr(1, k)] = groups[k] .. " (цвет)" end
  api.nvim_win_close(w, true)
  api.nvim_buf_delete(b, { force = true })
  for r, row in ipairs(grid) do
    for c, a in ipairs(row) do
      if ref[a] then out[#out + 1] = ("ячейка %d:%d в цвете %s"):format(r, c, ref[a]) end
    end
  end
  vim.cmd("redraw!")
  return out
]]

-- К6 (находка Н4): после disable не раскрашиваются ни правки, ни новые буферы, ни повторный FileType,
-- и отложенная перерисовка, взведённая правкой перед disable, не доходит; таймеров не остаётся
-- (libuv и timer_start); на экране — ни одной нашей ячейки (находка Э-3).
-- После enable — все буферы к возврату, дальше правки и новые буферы.
T["disable снимает метки и перестаёт следить за правками и буферами; enable возвращает всё"] = function()
  local timers0 = child.probe("timers")
  open({ "- ! a" })
  child.setup()
  eq(callout_rows(), { 0 })
  -- правка и disable в одном запросе: перерисовка правки ещё в полёте
  child.lua([[
    vim.api.nvim_buf_set_lines(0, 1, 1, false, { "- ? b" })
    require("md_callouts").disable()
  ]])
  eq(marks(), {})
  eq(child.lua(OURS_ON_SCREEN), {})
  child.api.nvim_buf_set_lines(0, 2, 2, false, { "- & c" })
  child.cmd("doautocmd FileType markdown")
  child.cmd("vsplit | enew")
  open({ "- ! новый" })
  local second = child.api.nvim_get_current_buf()
  -- ждёт родитель: дочерний Neovim тем временем простаивает и выполняет отложенное
  vim.uv.sleep(probe.SETTLE_MS)
  eq({ marks(1), marks(second) }, { {}, {} })
  eq(child.lua(OURS_ON_SCREEN), {})
  eq(child.probe("timers"), timers0)
  child.lua([[require("md_callouts").enable()]])
  eq({ callout_rows(1), callout_rows(second) }, { { 0, 1, 2 }, { 0 } })
  -- после enable правки снова раскрашиваются
  child.api.nvim_buf_set_lines(second, 1, 1, false, { "- ? после enable" })
  vim.uv.sleep(probe.SETTLE_MS)
  eq(callout_rows(second), { 0, 1 })
  -- и новые буферы — к возврату из FileType
  child.cmd("vsplit | enew")
  open({ "x", "- $ третий" })
  eq(callout_rows(), { 1 })
end

return T
