-- Стенд друга (требования 7809631788): его окружение без LazyVim целиком, в дочернем Neovim (0.13.0 в
-- первом прогоне, 0.12.7 друга — во втором, bin/check и bin/exam гоняют e2e на обеих версиях).
--   - conceallevel=3, concealcursor="" (LazyVim);
--   - tree-sitter markdown прячет косую экранирования (`\+` занимает одну клетку): в 0.13 — запрос
--     рантайма, в 0.12.7 — тот же запрос из nvim-treesitter у LazyVim (ниже, «; extends»);
--   - соседи: render-markdown (маркер `●`), obsidian.nvim (хранилище — временный каталог; v3.16.10
--     сам выключает свой интерфейс, когда в runtimepath есть render-markdown), gitsigns (знаки и
--     виртуальный текст автора строки в конце строки; файл — в настоящем git-репозитории);
--   - его настройка из 11 видов, иконки шириной 1 (Nerd Font, частная область Unicode).
-- Прогон дважды: контроль без нашего плагина и с ним. С ним: у каждой выноски маркер, одна клетка,
-- иконка, одна клетка, текст (решение владельца 18.12.2026: столбец иконок и столбец текста — один у всех
-- символов; баг друга: два пробела у `!!`, `->` и `\+`); текст и всё правее — как в контроле; строки, которые не выноски, и чужие метки (все namespace, и безымянные), опции окна
-- и подсветка соседей — как в контроле.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child) })

-- Настройка друга: 11 видов, иконки Nerd Font шириной 1.
local KINDS = {
  ["!"] = { name = "Warn", icon = vim.fn.nr2char(0xf071) },
  ["?"] = { name = "Question", icon = vim.fn.nr2char(0xf059) },
  ["@"] = { name = "Person", icon = vim.fn.nr2char(0xf007) },
  ["+"] = { name = "Solved", icon = vim.fn.nr2char(0xf00c) },
  ["~"] = { name = "Misc", icon = vim.fn.nr2char(0xf141) },
  ["!!"] = { name = "Important", icon = vim.fn.nr2char(0xf12a) },
  ["^"] = { name = "Up", icon = vim.fn.nr2char(0xf062) },
  ["$"] = { name = "Money", icon = vim.fn.nr2char(0xf155) },
  ["&"] = { name = "Note", icon = vim.fn.nr2char(0xf05a) },
  ["->"] = { name = "Next", icon = vim.fn.nr2char(0xf061) },
  ["-"] = { name = "Minus", icon = vim.fn.nr2char(0xf068) },
}

-- Его строки: { строка, символ (nil — не выноска), текст после разделителя }.
local LINES = {
  { "# Заметки" },
  { "" },
  { "- !! asdfasdf", "!!", "asdfasdf" },
  { "- \\+ 123123", "+", "123123" },
  { "- ! warning", "!", "warning" },
  { "- -> next step", "->", "next step" },
  { "- \\- x", "-", "x" },
  { "- [ ] x" },
  { "- [x] x" },
  { "- \\# не ключ" },
  { "- !x" },
  { "- !!!" },
  { "- обычный пункт" },
  { "" },
}

local BOOT = [[
  local root, ours, kinds, lines, level = vim.fn.getcwd(), ...
  -- репозиторий git с файлом заметки: gitsigns рисует только по файлам в репозитории
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local path = dir .. "/note.md"
  vim.fn.writefile(lines, path)
  local function git(...)
    -- дата коммита постоянная: gitsigns пишет относительное время, и прогоны не расходятся
    local date = "2020-01-01T00:00:00Z"
    local r = vim.system({ "git", "-c", "user.name=stand", "-c", "user.email=stand@example.invalid", ... },
      { cwd = dir, env = { GIT_AUTHOR_DATE = date, GIT_COMMITTER_DATE = date } }):wait()
    assert(r.code == 0, r.stderr)
  end
  git("init", "-q")
  git("add", "note.md")
  git("commit", "-q", "-m", "заметка")
  -- запрос nvim-treesitter (LazyVim): косая экранирования скрыта; в 0.13 он уже в рантайме
  local q = vim.fn.tempname()
  vim.fn.mkdir(q .. "/queries/markdown_inline", "p")
  vim.fn.writefile({
    "; extends",
    '((backslash_escape) @conceal (#offset! @conceal 0 0 0 -1) (#set! conceal ""))',
  }, q .. "/queries/markdown_inline/highlights.scm")
  vim.opt.rtp:append(q)
  vim.o.conceallevel, vim.o.concealcursor = level, ""
  for _, name in ipairs({ "render-markdown", "obsidian", "gitsigns" }) do
    vim.opt.rtp:prepend(root .. "/.deps/" .. name .. ".nvim")
    vim.cmd("runtime! plugin/" .. name .. ".lua")
  end
  require("render-markdown").setup({ debounce = 0 })
  require("obsidian").setup({
    workspaces = { { name = "stand", path = dir } },
    legacy_commands = false,
    ui = { enable = true, update_debounce = 0 },
  })
  require("gitsigns").setup({
    current_line_blame = true,
    current_line_blame_opts = { delay = 0, virt_text_pos = "eol" },
  })
  if ours then
    require("md_callouts").setup({ kinds = kinds })
  end
  vim.cmd("edit " .. vim.fn.fnameescape(path))
  vim.treesitter.get_parser(0):parse(true)
  vim.api.nvim_win_set_cursor(0, { #lines, 0 })
  vim.wo.conceallevel, vim.wo.concealcursor = level, ""
]]

-- Снимок: экран, чужие метки (все namespace, кроме нашего, и безымянные), опции окна и буфера.
local SNAP = [[
  local ours = vim.api.nvim_get_namespaces().md_callouts
  local names = {}
  for name, id in pairs(vim.api.nvim_get_namespaces()) do names[id] = name end
  local marks = {}
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
    local d = m[4]
    if d.ns_id ~= ours then
      local ns = names[d.ns_id] or "безымянный"
      d.ns_id = nil
      marks[#marks + 1] = ns .. " " .. m[2] .. ":" .. m[3] .. " " .. vim.inspect(d, { newline = "", indent = "" })
    end
  end
  table.sort(marks)
  vim.cmd("redraw!")
  local text = {}
  for r = 1, vim.o.lines - 2 do
    text[r] = {}
    for c = 1, vim.o.columns do text[r][c] = vim.fn.screenstring(r, c) end
  end
  local rows = {}
  for i = 1, vim.api.nvim_buf_line_count(0) do rows[i] = vim.fn.screenpos(0, i, 1).row end
  local by = {}
  for name, n in pairs({ rm = "render-markdown.nvim", gs = "gitsigns_blame", sign = "gitsigns_signs_", obs = "ObsidianUI" }) do
    local id = vim.api.nvim_get_namespaces()[n]
    by[name] = id and #vim.api.nvim_buf_get_extmarks(0, id, 0, -1, {}) or 0
  end
  return {
    marks = marks,
    text = text,
    rows = rows,
    count = by,
    conceallevel = vim.wo.conceallevel,
    concealcursor = vim.wo.concealcursor,
    hl = vim.tbl_count(vim.api.nvim_get_hl(0, {})),
  }
]]

-- Ждёт, пока чужое и экран перестанут меняться (gitsigns и render-markdown рисуют отложенно).
local function settled()
  local last, stable, snap = nil, 0, nil
  for _ = 1, 150 do
    vim.uv.sleep(30)
    snap = child.lua(SNAP)
    local s = vim.inspect({ snap.marks, snap.text })
    stable = (s == last) and stable + 1 or 0
    last = s
    if stable >= 3 then
      return snap
    end
  end
  error("стенд не успокоился за 4,5 с", 0)
end

local function run(ours)
  child.boot(20, 60)
  child.lua(BOOT, {
    ours,
    KINDS,
    vim.tbl_map(function(l)
      return l[1]
    end, LINES),
    3,
  })
  return settled()
end

-- ячейка начала text в экранной строке не левее from
local function find(row, text, from)
  local cells = {}
  for c = from, #row do
    if row[c] ~= "" then
      cells[#cells + 1] = { c, row[c] }
    end
  end
  local chars = vim.fn.split(text, "\\zs")
  for i = 1, #cells - #chars + 1 do
    local ok = true
    for k = 1, #chars do
      if cells[i + k - 1][2] ~= chars[k] then
        ok = false
        break
      end
    end
    if ok then
      return cells[i][1]
    end
  end
end

-- Первая непустая ячейка экранной строки — маркер.
local function marker_of(row)
  local m = 1
  while vim.trim(row[m]) == "" do
    m = m + 1
  end
  return m
end

T["стенд друга: маркер, клетка, иконка, клетка, текст; флажки и не выноски — как без нас; соседи целы"] = function()
  local control = run(false)
  -- предпосылки: соседи рисуют, косая скрыта, опции друга
  eq({ rm = control.count.rm > 0, gs = control.count.gs > 0 }, { rm = true, gs = true })
  eq({ control.conceallevel, control.concealcursor }, { 3, "" })
  local got = run(true)
  eq(got.marks, control.marks)
  eq({ got.conceallevel, got.concealcursor, got.hl >= control.hl }, { 3, "", true })
  eq(got.rows, control.rows)
  for i, l in ipairs(LINES) do
    local row_c, row_g = control.text[control.rows[i]], got.text[got.rows[i]]
    if l[2] then
      local what = { line = l[1], control = table.concat(row_c), got = table.concat(row_g) }
      -- косая записи скрыта у друга: в контроле `\+` занимает одну клетку
      if l[1]:find("\\", 1, true) then
        eq(
          { at = what, backslash_hidden = not table.concat(row_c):find("\\", 1, true) },
          { at = what, backslash_hidden = true }
        )
      end
      local t = find(row_c, l[3], 1)
      eq({ at = what, text_found = t ~= nil }, { at = what, text_found = true })
      -- маркер соседа (`●`, первая непустая ячейка контроля) и всё левее — как в контроле
      local m = marker_of(row_c)
      eq(
        { at = what, marker = table.concat(row_g, "", 1, m) },
        { at = what, marker = table.concat(row_c, "", 1, m) }
      )
      -- клетка, иконка, клетка; текст и всё правее — как в контроле, сдвинуто влево на остаток записи
      local shift = t - (m + 4)
      eq({ at = what, shift = shift }, { at = what, shift = #l[2] - 1 })
      eq({ at = what, rest = table.concat(row_g, "", m + 1) }, {
        at = what,
        rest = " " .. KINDS[l[2]].icon .. " " .. table.concat(row_c, "", t) .. (" "):rep(shift),
      })
    else
      eq(
        { line = l[1], screen = table.concat(row_g) },
        { line = l[1], screen = table.concat(row_c) }
      )
    end
  end
end

-- Снимок атрибутов экрана, чужих групп и эталон: ячейка виртуального текста с одной группой вида.
local ATTRS = [[
  local kinds = ...
  vim.cmd("redraw!")
  local text, attr = {}, {}
  for r = 1, vim.o.lines - 2 do
    text[r], attr[r] = {}, {}
    for c = 1, vim.o.columns do
      text[r][c] = vim.fn.screenstring(r, c)
      attr[r][c] = vim.fn.screenattr(r, c)
    end
  end
  local rows = {}
  for i = 1, vim.api.nvim_buf_line_count(0) do rows[i] = vim.fn.screenpos(0, i, 1).row end
  local hl = {}
  for name, def in pairs(vim.api.nvim_get_hl(0, {})) do
    if not name:find("^MdCallout") then
      hl[#hl + 1] = name .. " " .. vim.inspect(def, { newline = "", indent = "" })
    end
  end
  table.sort(hl)
  -- эталон: ячейка виртуального текста с одной группой вида (плавающее окно поверх, после снимка)
  local ref = {}
  local b = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(b, 0, -1, false, { "x" })
  local ns = vim.api.nvim_create_namespace("exam_ref")
  for sym, k in pairs(kinds) do
    vim.api.nvim_buf_clear_namespace(b, ns, 0, -1)
    vim.api.nvim_buf_set_extmark(b, ns, 0, 0,
      { virt_text = { { "x", "MdCallout" .. k.name } }, virt_text_pos = "overlay" })
    local w = vim.api.nvim_open_win(b, false,
      { relative = "editor", row = 0, col = 0, width = 1, height = 1, style = "minimal" })
    vim.wo[w].winhighlight = "NormalFloat:Normal"
    vim.cmd("redraw!")
    ref[sym] = vim.fn.screenattr(1, 1)
    vim.api.nvim_win_close(w, true)
  end
  vim.api.nvim_buf_delete(b, { force = true })
  return { text = text, attr = attr, rows = rows, hl = vim.fn.sha256(table.concat(hl, "\n")), ref = ref }
]]

-- Цвета видов друга — каждый свой; cterm — чтобы в атрибутах ячейки не осталось cterm группы темы под ним.
local COLORS = [[
  local kinds = ...
  local i = 0
  for _, k in pairs(kinds) do
    i = i + 1
    vim.api.nvim_set_hl(0, "MdCallout" .. k.name,
      { fg = 0x102030 + i * 0x0b0a09, bg = 0xfedcba, ctermfg = i, ctermbg = 0 })
  end
]]

-- Картинка-эталон владельца (18.12.2026): его документ и настройка, conceallevel 2, render-markdown, курсор на
-- пустой строке. У всех строк — маркер, клетка, иконка, клетка, текст: столбец иконок один и столбец текста
-- один. В режиме вставки — исходные записи (косая скрыта окном), маркер и запись — в цвете вида (решение
-- владельца 18.12.2026).
T["эталон владельца: !!, \\+, \\-, -> — иконки в одном столбце и текст в одном столбце; во вставке — записи"] = function()
  child.boot(12, 60)
  child.lua(BOOT, {
    true,
    KINDS,
    { "", "- !! one", "- \\+ two", "- \\- three", "- -> four" },
    2,
  })
  child.api.nvim_win_set_cursor(0, { 1, 0 })
  -- строки выносок: ячейка маркера и всё после него
  local function rows()
    local snap = settled()
    local out = {}
    for i = 2, 5 do
      local row = snap.text[snap.rows[i]]
      local m = marker_of(row)
      out[#out + 1] = { m, (table.concat(row, "", m + 1):gsub("%s+$", "")) }
    end
    return out, snap
  end
  local got, snap = rows()
  eq({ render_markdown = snap.count.rm > 0 }, { render_markdown = true })
  local m = got[1][1]
  eq(got, {
    { m, " " .. KINDS["!!"].icon .. " one" },
    { m, " " .. KINDS["+"].icon .. " two" },
    { m, " " .. KINDS["-"].icon .. " three" },
    { m, " " .. KINDS["->"].icon .. " four" },
  })
  child.lua(COLORS, { KINDS })
  child.type_keys("i")
  got, snap = rows()
  eq(got, { { m, " !! one" }, { m, " + two" }, { m, " - three" }, { m, " -> four" } })
  eq(child.wo.conceallevel, 2)
  local a = child.lua(ATTRS, { KINDS })
  for i, sym in ipairs({ "!!", "+", "-", "->" }) do
    local attr = a.attr[snap.rows[i + 1]]
    local head = { attr[m], attr[m + 1], attr[m + 2], attr[m + 1 + #sym] }
    local kind = a.ref[sym]
    eq({ symbol = sym, head = head }, { symbol = sym, head = { kind, kind, kind, kind } })
  end
  child.type_keys("<Esc>")
end

-- Находки Э-1 и Э-7: атрибуты ячеек сверяются в одном процессе (id screenattr разных процессов не
-- сравнимы): стенд друга без нас — контроль, затем setup в том же процессе (ленивая загрузка: буфер
-- открыт, К1 раскрашивает его к возврату). Цвета видов друга — каждый свой (как у его темы).
-- Иконка — ячейка виртуального текста с группой своего вида; строки, которые не выноски, — те же
-- атрибуты, что в контроле; в строке выноски маркер соседа (`●`) и всё правее текста (сдвинутое влево на
-- остаток записи) — тоже;
-- чужие группы подсветки — те же.
T["стенд друга в одном процессе: иконка — цвет своего вида, чужие цвета — как без нас"] = function()
  child.boot(20, 60)
  child.lua(BOOT, {
    false,
    KINDS,
    vim.tbl_map(function(l)
      return l[1]
    end, LINES),
    3,
  })
  child.lua(COLORS, { KINDS })
  settled()
  local control = child.lua(ATTRS, { KINDS })
  child.lua("require('md_callouts').setup({ kinds = ... })", { KINDS })
  settled()
  local got = child.lua(ATTRS, { KINDS })
  eq(got.hl, control.hl)
  eq(got.rows, control.rows)
  for i, l in ipairs(LINES) do
    local r = control.rows[i]
    local ac, ag = control.attr[r], got.attr[r]
    if l[2] then
      local row_c = control.text[r]
      local t = find(row_c, l[3], 1)
      local what = { line = l[1], got = table.concat(got.text[r]) }
      local m = marker_of(row_c)
      eq({ at = what, icon = got.text[r][m + 2] }, { at = what, icon = KINDS[l[2]].icon })
      eq({ at = what, icon_attr = ag[m + 2] }, { at = what, icon_attr = got.ref[l[2]] })
      -- маркер соседа и всё правее текста выноски — атрибуты контроля
      local stop = t + vim.fn.strdisplaywidth(l[3])
      local shift = #l[2] - 1
      eq({
        at = what,
        marker = vim.list_slice(ag, 1, m),
        rest = vim.list_slice(ag, stop - shift, #ag - shift),
      }, { at = what, marker = vim.list_slice(ac, 1, m), rest = vim.list_slice(ac, stop) })
    else
      eq({ line = l[1], attr = ag }, { line = l[1], attr = ac })
    end
  end
end

return T
