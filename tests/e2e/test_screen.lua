-- Э4 и критерий 3. Экран дочернего Neovim по ячейкам: иконка вида на месте записи символа любой длины
-- (1–3 знака, с косой и без) и ширины 1 и 2 не сдвигает текст и не съедает разделитель до него —
-- после иконки ровно одна клетка пробела, при conceallevel 0–3 (tree-sitter прячет косую в `\+`),
-- курсоре на строке, wrap и nowrap, number, list, табах. Ячейки до setup и после сравниваются целиком:
--   - иконка кончается в ячейке перед разделителем (пробелом) перед текстом; у выноски без текста —
--     в последней ячейке записи символа;
--   - от зазора после маркера до иконки — пробелы или прежние ячейки (скрытая запись символа);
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
    -- группы видов — каждая своим цветом, отличным от любой подсветки markdown
    local probe = require("exam.probe")
    for _, k in pairs(probe.KINDS) do
      api.nvim_set_hl(0, "MdCallout" .. k.name, { fg = 0x0f0f0f, bg = case.bg })
    end
    for sym, fg in pairs(case.fg) do
      api.nvim_set_hl(0, "MdCallout" .. probe.KINDS[sym].name, { fg = fg, bg = case.bg })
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
    -- иконка кончается в ячейке перед разделителем (пробел или таб любой ширины), у выноски без
    -- текста — в последней ячейке записи
    local stop = p.s and p.s - 1 or p.e
    local first = stop - res.width + 1
    eq({ at = what, room = first >= p.g }, { at = what, room = true })
    local cells = {}
    for c = first, stop do
      free[p.row][c] = true
      cells[#cells + 1] = a.text[p.row][c]
    end
    -- разделитель и текст — прежние (проверка ниже)
    eq({ at = what, icon = table.concat(cells) }, { at = what, icon = icon })
    -- от зазора до иконки — только пробелы: ни одного видимого знака записи (`- <-✓ three` — неверно,
    -- находка Э-2)
    for c = p.g, first - 1 do
      free[p.row][c] = true
      eq({ at = what, col = c, gap = a.text[p.row][c] }, { at = what, col = c, gap = " " })
    end
    -- иконка — в группе своего вида (MdCallout<имя>), как ячейка с одной этой группой (находки Н5,
    -- Э-1); текст выноски окрашен (обычный пункт — нет, проверка ниже)
    eq(
      { at = what, icon_attr = a.attr[p.row][first] },
      { at = what, icon_attr = res.kind_attr[p.sym] }
    )
    if p.t then
      eq(
        { at = what, text_colored = a.attr[p.row][p.t] ~= b.attr[p.row][p.t] },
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
  -- строка 1: «- ✓ купить молоко»: маркер с пробелом (у tree-sitter это узел @markup.list, его
  -- приоритет выше — цвет вида под ним) перекрашен; с 4-й ячейки до 17-й — ровно цвет вида
  eq({ a[1][1] ~= b[1][1], a[1][2] ~= b[1][2] }, { true, true })
  for c = 4, 17 do
    eq({ row = 1, col = c, attr = a[1][c] }, { row = 1, col = c, attr = color })
  end
  eq(vim.list_slice(a[1], 18, 40), vim.list_slice(b[1], 18, 40))
  -- строка 2 — обычный пункт: прежняя
  eq(a[2], b[2])
  -- строка 3 в цитате: «> » прежние, «- & в цитате» (3..14) — цветом вида
  eq(vim.list_slice(a[3], 1, 2), vim.list_slice(b[3], 1, 2))
  eq({ a[3][3] ~= b[3][3], a[3][4] ~= b[3][4] }, { true, true })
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
