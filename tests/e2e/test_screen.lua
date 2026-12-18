-- Э4 и критерий 3. Экран дочернего Neovim по ячейкам: иконка вида на месте записи символа любой длины
-- (1–3 знака, с косой и без) и ширины 1 и 2 — при conceallevel 0–3 (tree-sitter прячет косую в `\+`),
-- курсоре на строке, wrap и nowrap, number, list, табах. Ячейки до setup и после сравниваются целиком:
--   - иконка кончается в первой видимой ячейке записи символа: столбец иконок от символа не зависит
--     (решение владельца 18.12.2026);
--   - от зазора после маркера до иконки — пробелы;
--   - остаток записи (видимые ячейки после первой): окно скрывает знаки строки без следа (conceallevel 2
--     и 3, скрытие в строке действует) — остатка нет, всё правее сдвинуто влево ровно на его ширину;
--     иначе остаток — пробелы, правее всё на месте;
--   - все прочие ячейки (маркер, разделитель, текст, номера, другие строки) — прежние;
--   - атрибуты: от маркера до конца текста выноски — одни (цвет вида): иконка, зазор и текст в одной
--     группе (находка Н5: атрибуты ячеек иконки и зазора сверяются); обычный пункт — прежний.
-- Решение оркестратора 1: иконка шириной 2 при символе в одну ячейку занимает зазор и символ; зазор
-- последней ячейкой экранной строки — текст не сдвигается, иконку обрезает край окна.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child) })

-- { строка, байт начала зазора после маркера, текст после разделителя (nil — выноска без текста),
-- символ }; обычный пункт — без зазора. Вердикты строк сверены с эталоном.
local LINES = {
  { "- ! abc def", 1, "abc def", "!" },
  { "- abc def" },
  { "- !! important", 1, "important", "!!" },
  { "- -> next step", 1, "next step", "->" },
  { "- \\+ solved", 1, "solved", "+" },
  { "- <-> three", 1, "three", "<->" },
  { "1. \\# hash", 2, "hash", "#" },
  { "> - \\-\\> quoted", 3, "quoted", "->" },
  { "-\t? tab gap", 1, "tab gap", "?" },
  { ">\t-\t@ tabs", 3, "tabs", "@" },
  { "   - % indented", 4, "indented", "%" },
  { "  12) !! num", 5, "num", "!!" },
  { "- &\tafter tab", 1, "after tab", "&" },
  { "- !", 1, nil, "!" },
  { "- !!\tlong tab", 1, "long tab", "!!" },
}
local SYMBOLS = { "!", "?", "&", "@", "%", "!!", "->", "+", "#", "<->" }
-- Цвет групп видов на экране: у каждого вида свой, отличный от любой подсветки markdown (находка
-- Э-1 вердикта 7813791596: при одном цвете на все виды иконка чужой группой неотличима).
local KIND_BG = 0xfedcba
local function kind_fg(i)
  return 0x102030 + i * 0x0b0a09
end

-- В дочернем Neovim: снимок ячеек (текст и атрибуты) и позиции до setup.
local GRAB = [[
  local function grid()
    vim.cmd("redraw!")
    local text, attr = {}, {}
    for r = 1, vim.o.lines - 2 do
      text[r], attr[r] = {}, {}
      for c = 1, vim.o.columns do
        text[r][c] = vim.fn.screenstring(r, c)
        attr[r][c] = vim.fn.screenattr(r, c)
      end
    end
    return { text = text, attr = attr }
  end
  -- Эталонные атрибуты: ячейки с набором групп { {группа, приоритет}, … } каждая. nvim__inspect_cell
  -- под дочерним UI отдаёт неверный цвет (опыт research), поэтому сверяются id атрибутов screenattr.
  -- where = "virt": виртуальный текст плавающего окна с фоном Normal — как иконка (overlay);
  -- where = "text": текст обычного окна-сплита — как текст буфера под метками цвета.
  -- Окно открывается после снимка экрана и сразу закрывается.
  local function refs(specs, where)
    local b = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(b, 0, -1, false, { string.rep("x", #specs) })
    local ns = vim.api.nvim_create_namespace("exam_ref")
    local w, row
    if where == "text" then
      for i, sp in ipairs(specs) do
        for _, g in ipairs(sp) do
          -- { url = … } — ссылка ячейки, как у tree-sitter на тексте ссылки (метаданные url захвата)
          local opts = g.url and { end_col = i, url = g.url } or { end_col = i, hl_group = g[1], priority = g[2] }
          vim.api.nvim_buf_set_extmark(b, ns, 0, i - 1, opts)
        end
      end
      local keep = vim.api.nvim_get_current_win()
      vim.cmd("topleft 1split")
      w = vim.api.nvim_get_current_win()
      vim.api.nvim_win_set_buf(w, b)
      vim.wo[w].number, vim.wo[w].relativenumber, vim.wo[w].list = false, false, false
      vim.wo[w].signcolumn, vim.wo[w].foldcolumn = "no", "0"
      vim.api.nvim_set_current_win(keep)
      row = 1
    else
      local chunks = {}
      for i, sp in ipairs(specs) do
        chunks[i] = { "x", vim.tbl_map(function(g) return g[1] end, sp) }
      end
      vim.api.nvim_buf_set_extmark(b, ns, 0, 0, { virt_text = chunks, virt_text_pos = "overlay" })
      w = vim.api.nvim_open_win(b, false,
        { relative = "editor", row = 0, col = 0, width = #specs, height = 1, style = "minimal" })
      vim.wo[w].winhighlight = "NormalFloat:Normal"
      row = 1
    end
    vim.cmd("redraw!")
    local out = {}
    for i = 1, #specs do out[i] = vim.fn.screenattr(row, i) end
    vim.api.nvim_win_close(w, true)
    vim.api.nvim_buf_delete(b, { force = true })
    vim.cmd("redraw!")
    return out
  end
  local function find(g, row, text, from)
    local cells = {}
    for c = from, #g.text[row] do
      if g.text[row][c] ~= "" then cells[#cells + 1] = { c, g.text[row][c] } end
    end
    local chars = vim.fn.split(text, "\\zs")
    for i = 1, #cells - #chars + 1 do
      local ok = true
      for k = 1, #chars do
        if cells[i + k - 1][2] ~= chars[k] then ok = false break end
      end
      if ok then return cells[i][1] end
    end
  end
  local function last_nonblank(g, row, lo, hi)
    for c = hi, lo, -1 do
      if vim.trim(g.text[row][c]) ~= "" then return c end
    end
  end
]]

-- case.windows — окна одного буфера рядом (vsplit), у каждого свои опции, курсор и ширина;
-- case.current — номер текущего окна (по умолчанию первое). Без windows — одно окно с case.wo и
-- case.cursor.
local function run(case, icon, lines)
  child.boot(case.lines or 18, case.columns or 40)
  case.bg = KIND_BG
  case.fg = {}
  for i, sym in ipairs(SYMBOLS) do
    case.fg[sym] = kind_fg(i)
  end
  lines = lines or LINES
  return child.lua(GRAB .. [[
    local case, icon, lines, symbols = ...
    local api = vim.api
    if case.escape_query then
      -- запрос nvim-treesitter (LazyVim), как на стенде друга: косая экранирования скрыта и в 0.12.7
      local q = vim.fn.tempname()
      vim.fn.mkdir(q .. "/queries/markdown_inline", "p")
      vim.fn.writefile({
        "; extends",
        '((backslash_escape) @conceal (#offset! @conceal 0 0 0 -1) (#set! conceal ""))',
      }, q .. "/queries/markdown_inline/highlights.scm")
      vim.opt.rtp:append(q)
    end
    local buf = api.nvim_get_current_buf()
    api.nvim_buf_set_lines(buf, 0, -1, false, vim.tbl_map(function(l) return l[1] end, lines))
    vim.bo.filetype = "markdown"
    -- tree-sitter разбирает вставку markdown_inline отложенно: без полного разбора косая в `\+` ещё
    -- не скрыта и снимок «до» не тот (опыт research)
    vim.treesitter.get_parser(0):parse(true)
    local specs = case.windows or { { wo = case.wo, cursor = case.cursor } }
    local wins = { api.nvim_get_current_win() }
    for i = 2, #specs do
      vim.cmd("rightbelow vsplit")
      wins[i] = api.nvim_get_current_win()
    end
    for i, sp in ipairs(specs) do
      local w = wins[i]
      if sp.width then api.nvim_win_set_width(w, sp.width) end
      for k, v in pairs(sp.wo or {}) do vim.wo[w][k] = v end
    end
    for k, v in pairs(case.o or {}) do vim.o[k] = v end
    local cur = case.current or 1
    api.nvim_set_current_win(wins[cur])
    -- группы видов — каждая своим цветом, отличным от любой подсветки markdown; cterm — тоже: иначе под
    -- цветом вида в атрибутах ячейки остаётся cterm группы tree-sitter
    local probe = require("exam.probe")
    for _, k in pairs(probe.KINDS) do
      api.nvim_set_hl(0, "MdCallout" .. k.name, { fg = 0x0f0f0f, bg = case.bg })
    end
    for sym, fg in pairs(case.fg) do
      api.nvim_set_hl(0, "MdCallout" .. probe.KINDS[sym].name, { fg = fg, bg = case.bg, ctermfg = 1, ctermbg = 2 })
    end
    local function place()
      for i, sp in ipairs(specs) do
        local w = wins[i]
        if sp.cursor then api.nvim_win_set_cursor(w, sp.cursor) end
      end
    end
    place()
    local before = grid()
    -- предпосылка: видна ли косая записи `\+` (строка 5) до setup — в первом окне
    local p5 = api.nvim_buf_line_count(0) >= 5 and vim.fn.screenpos(wins[1], 5, 1) or { row = 0 }
    local backslash = p5.row > 0 and table.concat(before.text[p5.row]):find("\\+", 1, true) ~= nil
    local pos = {}
    for w, win in ipairs(wins) do
      local lo = api.nvim_win_get_position(win)[2] + 1
      local hi = lo + api.nvim_win_get_width(win) - 1
      for i, l in ipairs(lines) do
        if l[2] then
          local line = l[1]
          -- запись символа: от первого непробельного байта после зазора до пробела, таба или конца
          local s0 = l[2]
          while line:sub(s0 + 1, s0 + 1):match("[ \t]") do s0 = s0 + 1 end
          local sep = line:find("[ \t]", s0 + 1)
          local g = vim.fn.screenpos(win, i, l[2] + 1)
          local p = { lnum = i, win = w, row = g.row, g = g.col, lo = lo, hi = hi, sym = l[4] ~= vim.NIL and l[4] or nil }
          -- первая видимая ячейка записи: сразу за зазором
          p.f = g.col + vim.fn.virtcol({ i, s0 + 1 }, 1, win)[1] - vim.fn.virtcol({ i, l[2] + 1 }, 1, win)[1]
          -- скрывает ли окно знаки этой строки без следа
          local on_cursor = win == wins[cur] and vim.api.nvim_win_get_cursor(win)[1] == i
          p.hides = vim.wo[win].conceallevel >= 2
            and (not on_cursor or vim.wo[win].concealcursor:find("n", 1, true) ~= nil)
          p.tab = sep ~= nil and line:sub(sep, sep) == "\t"
          -- текст — строка; nil в середине списка приходит по RPC как vim.NIL
          if type(l[3]) == "string" then
            p.t = find(before, g.row, l[3], g.col)
            -- ячейка разделителя: левее текста на ширину разделителя в этом окне (virtcol). screenpos
            -- в 0.12.7 не учитывает скрытие в нетекущем окне (опыт research), текст — по снимку
            local from = line:find("[^ \t]", sep)
            local vs = vim.fn.virtcol({ i, sep }, 1, win)[1]
            local vt = vim.fn.virtcol({ i, from }, 1, win)[1]
            p.s = p.t and p.t - (vt - vs)
          else
            p.e = last_nonblank(before, g.row, lo, hi)
          end
          pos[#pos + 1] = p
        end
      end
    end
    local kinds = {}
    for _, s in ipairs(symbols) do kinds[s] = { name = probe.KINDS[s].name, icon = icon } end
    require("md_callouts").setup({ kinds = kinds, reveal = { cursor_line = false, modes = {} } })
    place()
    local p2 = vim.fn.screenpos(wins[1], math.min(2, api.nvim_buf_line_count(0)), 1)
    local after = grid()
    local specs_ref = {}
    for i, s in ipairs(symbols) do specs_ref[i] = { { "MdCallout" .. probe.KINDS[s].name, 50 } } end
    local ids = refs(specs_ref, "virt")
    local kind_attr = {}
    for i, s in ipairs(symbols) do kind_attr[s] = ids[i] end
    return { backslash = backslash, before = before, after = after, pos = pos, width = vim.fn.strdisplaywidth(icon), plain = p2.row, plain_col = p2.col, kind_attr = kind_attr }
  ]], { case, icon, lines, SYMBOLS })
end

local function check(res, icon, lines)
  local b, a = res.before, res.after
  local free = {} -- [row][col] = true: ячейка вправе измениться
  for _, p in ipairs(res.pos) do
    local what = { line = (lines or LINES)[p.lnum][1], window = p.win }
    free[p.row] = free[p.row] or {}
    -- иконка кончается в первой видимой ячейке записи
    local first = p.f - res.width + 1
    eq({ at = what, room = first >= p.g }, { at = what, room = true })
    eq(
      { at = what, icon = table.concat(a.text[p.row], "", first, p.f) },
      { at = what, icon = icon }
    )
    -- от зазора до иконки — только пробелы
    eq(
      { at = what, gap = table.concat(a.text[p.row], "", p.g, first - 1) },
      { at = what, gap = (" "):rep(first - p.g) }
    )
    -- остаток записи: ячейки от первой видимой до разделителя (пробел или таб любой ширины), у выноски
    -- без текста — до последней ячейки записи. Скрыт — всё правее сдвинуто влево на его ширину (разделитель-таб
    -- Neovim удлиняет на скрытое: таб сдвинут, текст за ним на месте); иначе — пробелы, правее — прежнее.
    -- Ни одного видимого знака записи (`- ✓-> three` — неверно, находка Э-2)
    local rest = (p.s and p.s - 1 or p.e) - p.f
    local shift = p.hides and not p.tab and rest or 0
    local want = {}
    for c = p.f + 1, p.hi do
      local from = c + shift
      if p.hides and p.tab and c < p.t then
        from = c + rest < p.t and c + rest or nil
      elseif from <= p.f + rest or from > p.hi then
        from = nil
      end
      want[#want + 1] = from and b.text[p.row][from] or " "
    end
    eq(
      { at = what, right = table.concat(a.text[p.row], "", p.f + 1, p.hi) },
      { at = what, right = table.concat(want) }
    )
    for c = p.g, p.hi do
      free[p.row][c] = true
    end
    -- иконка — в группе своего вида (MdCallout<имя>), как ячейка с одной этой группой (находки Н5,
    -- Э-1); текст выноски окрашен (обычный пункт — нет, проверка ниже)
    eq(
      { at = what, icon_attr = a.attr[p.row][first] },
      { at = what, icon_attr = res.kind_attr[p.sym] }
    )
    if p.t then
      eq(
        { at = what, text_colored = a.attr[p.row][p.t - shift] ~= b.attr[p.row][p.t] },
        { at = what, text_colored = true }
      )
    end
  end
  for r = 1, #b.text do
    for c = 1, #b.text[r] do
      if not (free[r] and free[r][c]) and a.text[r][c] ~= b.text[r][c] then
        eq(
          { row = r, col = c, screen = table.concat(a.text[r]) },
          { row = r, col = c, screen = table.concat(b.text[r]) }
        )
      end
    end
  end
  -- обычный пункт — атрибуты текста прежние (с маркера: колонку номеров перекрашивает relativenumber)
  local plain = res.plain
  eq(vim.list_slice(a.attr[plain], res.plain_col), vim.list_slice(b.attr[plain], res.plain_col))
end

local CASES = {
  { name = "wrap" },
  { name = "nowrap", wo = { wrap = false } },
  { name = "number и relativenumber", wo = { number = true, relativenumber = true } },
  { name = "list", wo = { list = true } },
  {
    name = "cursorline, курсор на символе выноски",
    wo = { cursorline = true },
    cursor = { 3, 2 },
  },
  { name = "conceallevel 0", wo = { conceallevel = 0 } },
  {
    name = "conceallevel 1 (косая заменена пробелом)",
    wo = { conceallevel = 1 },
    hides = true,
  },
  {
    name = "conceallevel 2, concealcursor nc",
    wo = { conceallevel = 2, concealcursor = "nc" },
    hides = true,
  },
  {
    name = "conceallevel 2, курсор на строке \\+, concealcursor пусто",
    wo = { conceallevel = 2, concealcursor = "" },
    cursor = { 5, 0 },
  },
  {
    name = "conceallevel 3, concealcursor n, курсор на \\+",
    wo = { conceallevel = 3, concealcursor = "n" },
    cursor = { 5, 0 },
    hides = true,
  },
  {
    name = "conceallevel 3, курсор вне выносок",
    wo = { conceallevel = 3, concealcursor = "" },
    cursor = { 2, 0 },
    hides = true,
  },
  {
    name = "conceallevel 2, list, cursorline, курсор на символе, concealcursor n",
    wo = { conceallevel = 2, concealcursor = "n", list = true, cursorline = true },
    cursor = { 4, 2 },
    hides = true,
  },
  { name = "tabstop 2", o = { tabstop = 2 } },
  { name = "tabstop 8, list", o = { tabstop = 8 }, wo = { list = true } },
}

for _, case in ipairs(CASES) do
  for _, icon in ipairs({ "✓", "🔥" }) do
    T[("%s, иконка %s шириной %d"):format(
      case.name,
      icon,
      vim.fn.strdisplaywidth(icon)
    )] = function()
      local res = run(case, icon)
      eq(res.width, vim.fn.strdisplaywidth(icon))
      -- рантайм 0.13 прячет косую экранирования (queries/markdown_inline/highlights.scm); 0.12.7 — нет
      local hides = case.hides and vim.fn.has("nvim-0.13") == 1
      eq({ backslash_visible = res.backslash }, { backslash_visible = not hides })
      check(res, icon)
    end
  end
end

-- Находка Э-2: два окна одного буфера рядом — у каждого свои conceallevel, concealcursor, курсор и
-- ширина; раскладка верна в каждом. Строка курсора открывает скрытое только в текущем окне.
local SPLITS = {
  {
    name = "conceallevel 0 в текущем окне, 2 в соседнем",
    windows = {
      { wo = { conceallevel = 0 }, width = 44 },
      { wo = { conceallevel = 2, concealcursor = "nc" } },
    },
  },
  {
    name = "conceallevel 2 в текущем окне, 0 в соседнем",
    windows = {
      { wo = { conceallevel = 2, concealcursor = "nc" }, width = 44 },
      { wo = { conceallevel = 0 } },
    },
  },
  {
    name = "conceallevel 2 в обоих, курсор текущего на \\+, курсор соседнего на \\#",
    windows = {
      { wo = { conceallevel = 2, concealcursor = "" }, cursor = { 5, 0 }, width = 44 },
      { wo = { conceallevel = 2, concealcursor = "" }, cursor = { 7, 0 } },
    },
  },
  {
    name = "текущее — правое узкое с conceallevel 3; левое — conceallevel 1, list, number",
    windows = {
      { wo = { conceallevel = 1, list = true, number = true }, width = 52 },
      { wo = { conceallevel = 3, concealcursor = "n" }, cursor = { 8, 0 } },
    },
    current = 2,
  },
}

-- Косую прячет и запрос LazyVim (как на стенде): иначе в 0.12.7 окна по скрытию не различаются.
for _, case in ipairs(SPLITS) do
  case.lines, case.columns, case.escape_query = 20, 80, true
  for _, icon in ipairs({ "✓", "🔥" }) do
    T[("два окна одного буфера: %s, иконка %s шириной %d"):format(
      case.name,
      icon,
      vim.fn.strdisplaywidth(icon)
    )] = function()
      local res = run(case, icon)
      check(res, icon)
    end
  end
end

-- Первая ячейка экранной строки, с которой в ней начинается text.
local function cell(row, text)
  for c = 1, #row do
    if vim.startswith(table.concat(row, "", c), text) then
      return c
    end
  end
end

-- Закон столбца (решение владельца 18.12.2026): записи символов из 1, 2 и 3 знаков, с косой и без, в одном
-- документе — иконки кончаются в одном столбце при любом conceallevel. При 2 и 3 и текст у всех в одном
-- столбце: после иконки ровно одна клетка. При 0 и 1 текст на прежнем месте, остаток записи — пробелы.
local RECORDS = {
  { "!", "!" },
  { "!!", "!!" },
  { "->", "->" },
  { "<->", "<->" },
  { "\\+", "+" },
  { "\\-\\>", "->" },
  { "\\<\\-\\>", "<->" },
}
for level = 0, 3 do
  for _, icon in ipairs({ "✓", "🔥" }) do
    T[("столбец иконок один у символов из 1–3 знаков, с косой и без: conceallevel %d, иконка %s шириной %d"):format(
      level,
      icon,
      vim.fn.strdisplaywidth(icon)
    )] = function()
      local lines = { { "обычный" }, { "" } }
      for _, r in ipairs(RECORDS) do
        lines[#lines + 1] = { "- " .. r[1] .. " текст", 1, "текст", r[2] }
      end
      local res = run({ wo = { conceallevel = level } }, icon, lines)
      for i, r in ipairs(RECORDS) do
        local was, now = res.before.text[i + 2], res.after.text[i + 2]
        local at, text = cell(now, icon), cell(now, "текст")
        eq(
          { record = r[1], icon_end = at and at + res.width - 1, text = text },
          { record = r[1], icon_end = 3, text = level >= 2 and 5 or cell(was, "текст") }
        )
        eq(
          { record = r[1], after_icon = table.concat(now, "", 4, text - 1) },
          { record = r[1], after_icon = (" "):rep(text - 4) }
        )
      end
    end
  end
end

-- Первый знак записи шириной 2: иконка кончается в его первой ячейке, вторая — пробел.
T["символ с широким первым знаком: иконка в его первой ячейке, вторая — пробел, остаток по правилу"] = function()
  child.boot(8, 40)
  child.api.nvim_buf_set_lines(
    0,
    0,
    -1,
    false,
    { "- 🔥 a", "- 🔥! b", "- 中 c", "- 中! d", "", "x" }
  )
  child.bo.filetype = "markdown"
  child.api.nvim_win_set_cursor(0, { 6, 0 })
  child.lua([[require("md_callouts").setup({ kinds = {
    ["🔥"] = { name = "Fire", icon = "✓" },
    ["🔥!"] = { name = "FireBang", icon = "✓" },
    ["中"] = { name = "Mid", icon = "★" },
    ["中!"] = { name = "MidBang", icon = "🌊" },
  } })]])
  for level, want in pairs({
    [0] = { "- ✓  a", "- ✓   b", "- ★  c", "-🌊   d" },
    [1] = { "- ✓  a", "- ✓   b", "- ★  c", "-🌊   d" },
    [2] = { "- ✓  a", "- ✓  b", "- ★  c", "-🌊  d" },
    [3] = { "- ✓  a", "- ✓  b", "- ★  c", "-🌊  d" },
  }) do
    child.wo.conceallevel = level
    local got = child.lua([[
      vim.cmd("redraw!")
      local out = {}
      for r = 1, 4 do
        local s = {}
        for c = 1, vim.o.columns do s[c] = vim.fn.screenstring(r, c) end
        out[r] = vim.trim(table.concat(s))
      end
      return out
    ]])
    eq({ level = level, rows = got }, { level = level, rows = want })
  end
end

-- Строки выделения окна буфера не скрывают знаков, если в concealcursor нет «v» (так рисует Neovim, в том
-- числе в соседнем окне того же буфера): остаток записи там — пробелы, ни одного видимого знака записи.
-- Кадр — без принудительной перерисовки, как у пользователя.
T["выделение в двух окнах одного буфера: остаток записи в его строках — пробелы, в прочих скрыт"] = function()
  child.boot(10, 60)
  child.api.nvim_buf_set_lines(
    0,
    0,
    -1,
    false,
    { "- -> раз", "- -> два", "- <-> три", "- -> пять", "", "x" }
  )
  child.bo.filetype = "markdown"
  child.lua([[
    vim.treesitter.get_parser(0):parse(true)
    vim.cmd("rightbelow vsplit")
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do vim.wo[w].conceallevel = 2 end
    vim.cmd("wincmd p")
    require("md_callouts").setup({
      kinds = { ["->"] = { name = "Next", icon = "✓" }, ["<->"] = { name = "Both", icon = "✓" } },
      reveal = { cursor_line = false, modes = {} },
    })
  ]])
  local HID, SHOWN =
    {
      "- ✓ раз",
      "- ✓ два",
      "- ✓ три",
      "- ✓ пять",
    }, {
      "- ✓  раз",
      "- ✓  два",
      "- ✓   три",
      "- ✓  пять",
    }
  -- shown[n] — строки окна n (с 1), где скрытия нет
  local function rows(what, shown)
    local got = child.lua([[
      local out = {}
      for n, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        local lo = vim.api.nvim_win_get_position(w)[2]
        out[n] = {}
        for r = 1, 4 do
          local s = {}
          for c = lo + 1, lo + vim.api.nvim_win_get_width(w) do s[#s + 1] = vim.fn.screenstring(r, c) end
          out[n][r] = (table.concat(s):gsub("%s+$", ""))
        end
      end
      return out
    ]])
    local want = { {}, {} }
    for n = 1, 2 do
      for r = 1, 4 do
        want[n][r] = vim.tbl_contains(shown[n], r) and SHOWN[r] or HID[r]
      end
    end
    eq({ what = what, rows = got }, { what = what, rows = want })
  end
  child.type_keys("6G")
  rows("без выделения", { {}, {} })
  child.type_keys("2G")
  rows("курсор в строке 2", { { 2 }, {} })
  child.type_keys("V")
  rows("V", { { 2 }, { 2 } })
  child.type_keys("j")
  rows("V, j", { { 2, 3 }, { 2, 3 } })
  child.type_keys("k", "k")
  rows("V, вверх", { { 1, 2 }, { 1, 2 } })
  child.type_keys("<Esc>")
  rows("<Esc>", { { 1 }, {} })
  child.type_keys("gh")
  rows("gh", { { 1 }, { 1 } })
  child.type_keys("<Esc>")
  child.cmd("set concealcursor=nv")
  child.type_keys("2G", "V", "j")
  rows("V, j при concealcursor=nv", { {}, { 2, 3 } })
  child.type_keys("<Esc>")
end

T["ширина иконки — по ambiwidth окна: ◆ при ambiwidth=double занимает две ячейки"] = function()
  local res = run({ name = "ambiwidth", o = { ambiwidth = "double" } }, "◆")
  eq(res.width, 2)
  check(res, "◆")
end

-- Узкое окно (12 колонок — меньше Neovim не даёт): «> > > > > - » занимает ровно 12 ячеек, зазор
-- после маркера — последняя ячейка экранной строки, символ — первая ячейка следующей.
for _, icon in ipairs({ "✓", "🔥" }) do
  T[("узкое окно, зазор — последняя ячейка экранной строки: текст на месте, иконка %s шириной %d"):format(
    icon,
    vim.fn.strdisplaywidth(icon)
  )] = function()
    local res = run({ name = "край", columns = 12 }, icon, { { "> > > > > - ! abc def" } })
    local b, a = res.before.text, res.after.text
    for r = 1, #b do
      for c = 1, #b[r] do
        local free = (r == 1 and c == 12) or (r == 2 and c == 1)
        if not free and a[r][c] ~= b[r][c] then
          eq(
            { row = r, col = c, screen = table.concat(a[r]) },
            { row = r, col = c, screen = table.concat(b[r]) }
          )
        end
      end
    end
    eq(b[2][1], "!")
    if res.width == 1 then
      eq(a[2][1], icon)
    end
  end
end

-- Цвет: каждая ячейка выноски — от маркера до конца строки, в продолжении — с текста абзаца — в цвете
-- вида, многобайтные знаки целиком; отступ, префиксы цитаты и обычный пункт — прежние
-- (решение владельца 7811327349).
T["выноска в цвете вида от маркера до последней ячейки, продолжение — с текста; отступ и > — нет"] = function()
  local lines = {
    { "- ! купить молоко", 1, "купить молоко" },
    { "- купить молоко" },
    { "> - & в цитате", 3, "в цитате" },
    { "  лениво дальше" },
  }
  local res = run({ name = "цвет", columns = 40 }, "✓", lines)
  local b, a = res.before.attr, res.after.attr
  -- иконка — виртуальный текст (сверяется в матрице выше), здесь — ячейки текста буфера
  local color = a[1][5]
  eq(color ~= b[1][5], true)
  -- строка 1: «- ✓ купить молоко»: маркер (у tree-sitter это узел @markup.list) и с 4-й ячейки до 17-й —
  -- ровно цвет вида; 2-я и 3-я — виртуальный текст
  for _, c in ipairs({ 1, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17 }) do
    eq({ row = 1, col = c, attr = a[1][c] }, { row = 1, col = c, attr = color })
  end
  eq(vim.list_slice(a[1], 18, 40), vim.list_slice(b[1], 18, 40))
  -- строка 2 — обычный пункт: прежняя
  eq(a[2], b[2])
  -- строка 3 в цитате: «> » прежние, «- & в цитате» (3..14) — цветом вида
  eq(vim.list_slice(a[3], 1, 2), vim.list_slice(b[3], 1, 2))
  eq({ row = 3, marker = a[3][3] }, { row = 3, marker = res.kind_attr["&"] })
  for c = 6, 14 do
    eq({ row = 3, col = c, attr = a[3][c] }, { row = 3, col = c, attr = a[3][6] })
  end
  eq(a[3][6] ~= b[3][6], true)
  -- строка 4, ленивое продолжение: отступ прежний, «лениво дальше» (3..15) — цветом вида
  eq(vim.list_slice(a[4], 1, 2), vim.list_slice(b[4], 1, 2))
  for c = 3, 15 do
    eq({ row = 4, col = c, attr = a[4][c] }, { row = 4, col = c, attr = a[4][3] })
  end
  eq(vim.list_slice(a[4], 16, 40), vim.list_slice(b[4], 16, 40))
end

-- От маркера до конца записи символа цвет вида — поверх tree-sitter (решение владельца 18.12.2026): маркер
-- (@markup.list) и запись с косой (@string.escape) — в цвете вида в обычном режиме, на строке курсора и во
-- вставке. Текст за символом — по прежнему правилу: жирный сохраняет свой цвет. Отступ, `>` цитаты, обычный
-- пункт и строка продолжения — как без нас. Группы tree-sitter заданы тестом.
T["маркер и запись символа — в цвете вида поверх tree-sitter: обычный режим, строка курсора, вставка"] = function()
  local lines = {
    "- ! **bold** a",
    "1. \\+ plus",
    "> * -> next",
    "  2) \\-\\> esc",
    "+ ? ask",
    "  **lazy**",
    "- plain \\+",
    "",
    "x",
  }
  -- строка → { байты от маркера до конца записи (с 1, включая), знаков в маркере }
  local heads = { { 1, 3, 1 }, { 1, 5, 2 }, { 3, 6, 1 }, { 3, 9, 2 }, { 1, 3, 1 } }
  child.boot(12, 40)
  child.lua(GRAB .. [[
    _G.grid, _G.refs = grid, refs
    vim.api.nvim_set_hl(0, "@markup.list", { fg = 0xff966c })
    vim.api.nvim_set_hl(0, "@string.escape", { fg = 0xaa00aa })
    vim.api.nvim_set_hl(0, "@punctuation.special", { fg = 0x00aaaa })
    vim.api.nvim_set_hl(0, "@markup.strong", { fg = 0x0000aa, bold = true })
    vim.api.nvim_buf_set_lines(0, 0, -1, false, ...)
    vim.bo.filetype = "markdown"
    vim.treesitter.start(0, "markdown")
    vim.treesitter.get_parser(0):parse(true)
  ]], { lines })
  child.api.nvim_win_set_cursor(0, { 9, 0 })
  local before = child.lua("return grid()")
  child.lua([[
    local kind = { name = "Bang", icon = "B" }
    local ask = { name = "Ask", icon = "A" }
    require("md_callouts").setup({ kinds = { ["!"] = kind, ["+"] = kind, ["->"] = kind, ["?"] = ask } })
    vim.api.nvim_set_hl(0, "MdCalloutBang", { fg = 0x123456, ctermfg = 1 })
    vim.api.nvim_set_hl(0, "MdCalloutAsk", { fg = 0x654321, ctermfg = 2 })
  ]])
  local ref = child.lua([[
    return refs({
      { { "MdCalloutBang", 50 } },
      { { "MdCalloutAsk", 50 } },
      { { "MdCalloutBang", 50 }, { "@markup.strong", 100 } },
      { { "MdCalloutAsk", 50 }, { "@markup.strong", 100 } },
    }, "text")
  ]])
  -- shown(l) — видна ли запись символа; у прочих выносок под иконкой виртуальный текст (матрица выше)
  local function check_heads(what, shown)
    local got = child.lua("return grid()")
    for l, head in ipairs(heads) do
      local from, to, marker = unpack(head)
      local want = l == 5 and ref[2] or ref[1]
      local stop = shown(l) and to or from + marker - 1
      local cells, kind = {}, {}
      for c = from, stop do
        cells[#cells + 1], kind[#kind + 1] = got.attr[l][c], want
      end
      eq(
        { at = what, line = lines[l], cells = cells },
        { at = what, line = lines[l], cells = kind }
      )
      eq(
        { at = what, line = lines[l], prefix = vim.list_slice(got.attr[l], 1, from - 1) },
        { at = what, line = lines[l], prefix = vim.list_slice(before.attr[l], 1, from - 1) }
      )
    end
    eq({ at = what, bold = got.attr[1][7], lazy = got.attr[6][5] }, {
      at = what,
      bold = ref[3],
      lazy = ref[4],
    })
    eq({ at = what, plain = got.attr[7] }, { at = what, plain = before.attr[7] })
  end
  check_heads("обычный режим", function()
    return false
  end)
  for l = 1, 5 do
    child.type_keys(l .. "G")
    check_heads("курсор в строке " .. l, function(row)
      return row == l
    end)
  end
  child.type_keys("9G", "i")
  check_heads("вставка", function()
    return true
  end)
  child.type_keys("<Esc>")
end

-- Встроенная разметка внутри выноски (код, жирный, ссылка) сохраняет цвета tree-sitter, цвет вида
-- ложится под них (у друга это держала опция приоритета текста): буквы `code`, `bold`, `link` —
-- как ячейки «вид (приоритет 50) + группа tree-sitter (приоритет 100)», прочий текст — как «вид».
-- Группы tree-sitter заданы тестом, чтобы эталон не зависел от темы.
T["код, жирный и ссылка в выноске сохраняют цвета tree-sitter, цвет вида — под ними"] = function()
  child.boot(8, 40)
  local res = child.lua(GRAB .. [[
    vim.api.nvim_set_hl(0, "@markup.raw", { fg = 0xaa0000 })
    vim.api.nvim_set_hl(0, "@markup.strong", { bold = true })
    vim.api.nvim_set_hl(0, "@markup.link.label", { fg = 0x00aa00, underline = true })
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "- ! a `code` **bold** [link](u) z" })
    vim.bo.filetype = "markdown"
    require("md_callouts").setup({ kinds = { ["!"] = { name = "Bang", icon = "B" } }, reveal = { cursor_line = false, modes = {} } })
    vim.api.nvim_set_hl(0, "MdCalloutBang", { fg = 0x123456 })
    vim.treesitter.get_parser(0):parse(true)
    local g = grid()
    local ref = refs({
      { { "MdCalloutBang", 50 } },
      { { "MdCalloutBang", 50 }, { "@markup.raw", 100 } },
      { { "MdCalloutBang", 50 }, { "@markup.strong", 100 } },
      { { "MdCalloutBang", 50 }, { "@markup.link.label", 100 }, { url = "u" } },
    }, "text")
    return { row = g.attr[1], text = g.text[1], ref = ref,
      ts = vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] ~= nil }
  ]])
  eq(res.ts, true)
  local line = table.concat(res.text)
  local function cells(word, want)
    local at = line:find(word, 1, true)
    for c = at, at + #word - 1 do
      eq({ word = word, col = c, attr = res.row[c] }, { word = word, col = c, attr = want })
    end
  end
  cells("a", res.ref[1])
  cells("z", res.ref[1])
  cells("code", res.ref[2])
  cells("bold", res.ref[3])
  cells("link", res.ref[4])
end

return T
