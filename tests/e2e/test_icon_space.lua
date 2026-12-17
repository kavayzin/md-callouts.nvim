-- Пробел после иконки (#5). С настройкой icon_space между иконкой и текстом выноски на одну клетку
-- больше, чем пробелов в буфере после записи символа, и текст сдвинут вправо ровно на одну клетку
-- против экрана того же окна до setup. Буфер не меняется. У выноски без текста клетки нет.
-- Что без настройки ровно одна клетка, держит ядро (#2: test_screen, test_stand) — здесь не
-- проверяется. Закон держится для символов длиной 1–3 и с экранированием, иконок шириной 1 и 2, при
-- conceallevel 0–3, рядом с render-markdown и markview, в узком окне с переносом, при движениях
-- курсора и после цепочек правок. Замер — по ячейкам окна (tests/e2e/icon_space.lua): иконку ядро
-- рисует по окну (К3), из меток её не прочесть.
-- Быстрый срез (bin/check) — по одному кейсу на правило; полный объём — bin/exam (MD_CALLOUTS_EXAM).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local S = require("e2e.icon_space")
local gen = require("exam.gen")
local full = require("exam.child").full
local child = S.child()

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

-- Настройка — только булево: иное значение — отказ при setup (решение владельца 7811327940, п. 1;
-- текст отказа — как у ядра, решение 7816674996, п. 4), без следа в буфере.
local BAD = full and { "yes", 1, 0, {}, "true" } or { "yes" }
T["icon_space — только true или false: иное значение — отказ при setup с понятным текстом"] = function()
  child.boot(10, 40)
  child.edit({ "- ! a" })
  for _, v in ipairs(BAD) do
    local res = child.lua(
      [[
      local key, v = ...
      local ok, err = pcall(require("md_callouts").setup,
        { kinds = { ["!"] = { name = "Bang", icon = "B" } }, [key] = v })
      local id = vim.api.nvim_get_namespaces().md_callouts
      return { ok = ok, err = tostring(err),
        marks = id and #vim.api.nvim_buf_get_extmarks(0, id, 0, -1, {}) or 0 }
    ]],
      { S.OPTION, v }
    )
    local text = res.err:find("md_callouts", 1, true)
      and res.err:find(S.OPTION, 1, true)
      and res.err:find(vim.inspect(v), 1, true)
    eq(
      { value = v, refused = not res.ok, text = text ~= nil, marks = res.marks },
      { value = v, refused = true, text = true, marks = 0 }
    )
  end
end

-- Символы критерия 1: длина 1, 2, 3 и экранированный `\+` (символ `+`).
local WORDS = { "!", "!!", "->", "<->", "\\+" }
local function kinds(icon_of)
  return {
    ["!"] = { name = "Bang", icon = icon_of("!") },
    ["!!"] = { name = "Twice", icon = icon_of("!!") },
    ["->"] = { name = "Arrow", icon = icon_of("->") },
    ["<->"] = { name = "Both", icon = icon_of("<->") },
    ["+"] = { name = "Plus", icon = icon_of("+") },
  }
end
local function symbol(word)
  return (word:gsub("\\(%p)", "%1"))
end

-- Выноски с текстом; два пробела после символа — клеток 3 (решение 7811327940, п. 2).
local DOC = {
  "# Список",
  "",
  "- ! alpha один",
  "- !! beta два",
  "- -> gamma три",
  "- <-> трёх знаков",
  "- \\+ delta четыре",
  "  - !! nested",
  "",
  "> - -> quoted",
  "",
  "1. ! ordered",
  "",
  "2) \\+ paren",
  "",
  "- !  два пробела",
  "",
  "- обычный пункт",
}
-- Строки выносок DOC: { lnum, t, word, gap }.
local function callouts(lines)
  local out = {}
  for i, l in ipairs(lines) do
    for _, w in ipairs(WORDS) do
      local s, e = l:find("^[ >]*[-*+%d][.)]? " .. vim.pesc(w) .. "( +)")
      if s then
        local spaces = #l:match("^[ >]*[-*+%d][.)]? " .. vim.pesc(w) .. "( +)")
        out[#out + 1] = { lnum = i, t = e, word = w, gap = S.gap(spaces) }
      end
    end
  end
  return out
end
local ROWS = callouts(DOC)

-- Сосед: настоящий плагин из .deps (bin/deps), до нашего setup; debounce = 0 (решение 7811327349, п. 4).
local function load_neighbour(name)
  child.lua(
    [[
    local root, name = vim.fn.getcwd(), ...
    vim.opt.rtp:prepend(root .. "/.deps/" .. name .. ".nvim")
    vim.cmd("runtime! plugin/" .. name .. ".lua")
    require(name).setup({ debounce = 0 })
  ]],
    { name }
  )
end

-- Сосед действительно рисует на строках выносок: его метки есть (иначе тест соседей пуст).
local function neighbour_marks()
  return child.lua([[
    local ours, n = vim.api.nvim_get_namespaces().md_callouts, 0
    for _, id in pairs(vim.api.nvim_get_namespaces()) do
      if id ~= ours then
        n = n + #vim.api.nvim_buf_get_extmarks(0, id, { 2, 0 }, { 8, -1 }, {})
      end
    end
    return n
  ]])
end

-- Документ :edit (соседям нужен BufWinEnter), экран до setup — контроль, setup с настройкой, замер.
local function check(icon_of, neighbour, conceal)
  child.boot(24, 60)
  child.o.signcolumn = "no"
  if neighbour then
    load_neighbour(neighbour)
  end
  child.edit(DOC)
  if conceal then
    child.wo.conceallevel = conceal
  end
  child.api.nvim_win_set_cursor(0, { #DOC, 0 })
  if neighbour then
    child.lua("vim.wait(200, function() return false end, 20)")
    eq(
      { neighbour = neighbour, draws = neighbour_marks() > 0 },
      { neighbour = neighbour, draws = true }
    )
  end
  local control = child.control(ROWS)
  child.setup_space(kinds(icon_of), true)
  local rows = {}
  for i, r in ipairs(ROWS) do
    rows[i] = { lnum = r.lnum, t = r.t, icon = icon_of(symbol(r.word)), gap = r.gap }
  end
  local res = child.lua("return icon_space.settle(...)", { rows })
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), DOC)
  for i, r in ipairs(rows) do
    local what = ("строка %d %q"):format(r.lnum, DOC[r.lnum])
    eq(S.report(what, res[i], r.icon, r.gap), S.expected(what, r.icon, r.gap))
    eq(
      { what = what, shift = res[i].row == control[i].row and res[i].col - control[i].col },
      { what = what, shift = 1 }
    )
  end
end

local ICONS = {
  {
    "шириной 1",
    function()
      return "✓"
    end,
  },
  {
    "шириной 2",
    function()
      return "🔥"
    end,
  },
  {
    "шириной 1 и 2 вперемешку",
    function(sym)
      return (sym == "!" or sym == "->") and "🔥" or "✓"
    end,
  },
}
-- Окружение строки: сосед или conceallevel окна. Встроенный ftplugin markdown Neovim включает
-- tree-sitter, и его запрос прячет косую экранирования при conceallevel 2 и 3: `\+` на экране — `+`
-- (решение владельца 7811327940, п. 4: и там клеток на одну больше).
local AROUND = {
  { name = "" },
  { name = " — conceallevel 1", conceal = 1 },
  { name = " — conceallevel 2", conceal = 2 },
  { name = " — conceallevel 3", conceal = 3 },
  { name = " — рядом с render-markdown", neighbour = "render-markdown" },
  { name = " — рядом с markview", neighbour = "markview" },
}

-- Быстрый срез: один кейс — иконки шириной 1 и 2 вперемешку, без соседей; полный — все 18.
for ai, a in ipairs(AROUND) do
  for ii, ic in ipairs(ICONS) do
    if full or (ai == 1 and ii == 3) then
      T[("с настройкой после иконки %s на клетку больше, чем пробелов в буфере, текст сдвинут на одну%s"):format(
        ic[1],
        a.name
      )] = function()
        check(ic[2], a.neighbour or false, a.conceal)
      end
    end
  end
end

-- Выноска без текста (`- !` в конце строки): клетки после иконки нет (решение 7811327940, п. 5).
-- Видно по концу строки в режиме list: `$` стоит там же, где до setup.
T["выноска без текста — виртуальной клетки после иконки нет"] = function()
  child.boot(10, 40)
  child.edit({ "- !", "- !! x", "конец" })
  child.wo.list, child.wo.listchars = true, "eol:$"
  child.api.nvim_win_set_cursor(0, { 3, 0 })
  -- клетка `$` конца строки 1 на экране
  local function eol()
    return child.lua([[
      vim.cmd("redraw!")
      local row = vim.fn.screenpos(0, 1, 1).row
      for c = 1, vim.o.columns do
        if vim.fn.screenstring(row, c) == "$" then
          return c
        end
      end
    ]])
  end
  local before = eol()
  child.setup_space(
    { ["!"] = { name = "Bang", icon = "✓" }, ["!!"] = { name = "Twice", icon = "W" } },
    true
  )
  -- предпосылка: настройка действует — у соседней выноски с текстом клеток 2
  local m =
    child.lua("return icon_space.settle(...)[1]", { { { lnum = 2, t = 5, icon = "W", gap = 2 } } })
  eq(S.report("строка 2", m, "W", 2), S.expected("строка 2", "W", 2))
  local after = eol()
  eq({ eol_cell = after }, { eol_cell = before })
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), { "- !", "- !! x", "конец" })
end

-- Закон на случайных документах: символы длиной 1–3 из знаков пунктуации, с экранированием и без,
-- иконки шириной 1 и 2 (в том числе по ambiwidth окна), маркеры, цитаты, зазор 1–3 пробела.
-- Иконка Nerd Font из области частного использования (U+F00C): ширина 1, при ambiwidth=double — 2.
local NERD = "\239\128\140"
local PLAIN = {
  "!",
  "?",
  "&",
  "@",
  "$",
  "%",
  "=",
  "^",
  ":",
  ";",
  ",",
  "|",
  "'",
  '"',
  "(",
  ")",
  "{",
  "}",
  "/",
  "~",
}
local ESCAPED = { "+", "*", "-", ">", "#", "_", "!", "?", "~", "<" }
local ICON_SET = { "✓", "🔥", "中", NERD, "◆", "→", "★", "✗" }
local TEXTS =
  { "alpha", "текст", "中文 и", "é x", "42 штуки", "z", "ёлка — ok" }
local MARKERS = { "-", "*", "+", "1.", "1)", "7.", "> -", "> 1." }

local function random_word(r)
  local n = r.int(3)
  local w, sym = {}, {}
  for i = 1, n do
    local c
    if r.chance(0.3) then
      c = r.pick(ESCAPED)
      w[i] = "\\" .. c
    else
      c = r.pick(PLAIN)
      -- ~~~ — забор блока кода; &# — начало ссылки на знак
      if c == "~" and i == 3 and sym[1] == "~" and sym[2] == "~" then
        c = "!"
      end
      w[i] = c
    end
    sym[i] = c
  end
  return table.concat(w), table.concat(sym)
end

local function random_doc(seed)
  local r = gen.rng(seed)
  local ks, lines, rows, used = {}, {}, {}, {}
  local wide = r.chance(0.3)
  for k = 1, 1 + r.int(4) do
    local word, sym = random_word(r)
    if not used[sym] then
      used[sym] = true
      local icon = r.pick(ICON_SET)
      ks[sym] = { name = "K" .. k, icon = icon }
      for _ = 1, r.int(2) do
        local marker, gap = r.pick(MARKERS), (" "):rep(r.int(3))
        local spaces = r.chance(0.8) and 1 or 2
        lines[#lines + 1] = marker .. gap .. word .. (" "):rep(spaces) .. r.pick(TEXTS)
        rows[#rows + 1] =
          { lnum = #lines, t = #marker + #gap + #word + spaces, icon = icon, gap = S.gap(spaces) }
        lines[#lines + 1] = ""
      end
    end
  end
  return {
    kinds = ks,
    lines = lines,
    rows = rows,
    ambiwidth = wide and "double" or "single",
    conceal = r.int(4) - 1,
  }
end

-- Один процесс на зерно: экран до setup — контроль, затем setup с настройкой и замер.
local function law(seed)
  local d = random_doc(seed)
  child.boot(40, 60)
  child.o.ambiwidth = d.ambiwidth
  child.edit(d.lines)
  child.wo.conceallevel = d.conceal
  child.api.nvim_win_set_cursor(0, { #d.lines, 0 })
  local control = child.control(d.rows)
  child.setup_space(d.kinds, true)
  local res = child.lua("return icon_space.settle(...)", { d.rows })
  if not vim.deep_equal(child.api.nvim_buf_get_lines(0, 0, -1, false), d.lines) then
    return "буфер изменён"
  end
  for i, r in ipairs(d.rows) do
    local m = res[i]
    if m.err or m.gap ~= r.gap or m.icon ~= r.icon then
      return ("строка %q, ambiwidth=%s, conceallevel=%d: клеток %s, иконка %q (ждали %d и %q)%s\n%s"):format(
        d.lines[r.lnum],
        d.ambiwidth,
        d.conceal,
        tostring(m.gap),
        tostring(m.icon),
        r.gap,
        r.icon,
        m.err and (", " .. m.err) or "",
        tostring(m.screen)
      )
    end
    if m.row == control[i].row and m.col - control[i].col ~= 1 then
      return ("строка %q: текст сдвинут на %d клеток, а не на 1"):format(
        d.lines[r.lnum],
        m.col - control[i].col
      )
    end
  end
end

T["закон на случайных документах: с настройкой клеток на одну больше, чем пробелов, для любых символов и ширин"] = function()
  local base = tonumber(vim.env.MD_CALLOUTS_SEED) or 5005
  local count = full and 300 or 1
  for seed = base, base + count - 1 do
    local err = law(seed)
    if err then
      error(("зерно %d (повтор: MD_CALLOUTS_SEED=%d): %s"):format(seed, seed, err), 0)
    end
  end
end

-- Перенос строки в узком окне: весь текст пункта виден по своим клеткам, по порядку, ничего не съедено;
-- на строке экрана с иконкой между ней и текстом ровно 2 клетки. Полный объём перебирает ширины окна
-- 12–30 (все положения зазора относительно края), быстрый срез — каждую третью.
local LONG = "- !! alpha beta gamma delta epsilon zeta eta theta"
local LONG_T = 5
-- Быстрый срез — только wrap; полный — и linebreak, breakindent, showbreak.
for ci, case in ipairs({
  { name = "wrap" },
  {
    name = "wrap, linebreak, breakindent, showbreak",
    wo = { linebreak = true, breakindent = true, showbreak = ">>" },
  },
}) do
  if not full and ci > 1 then
    break
  end
  T["перенос в узком окне с настройкой: текст виден целиком, " .. case.name] = function()
    child.boot(20, 40)
    child.setup_space({ ["!!"] = { name = "Twice", icon = "🔥" } }, true)
    child.edit({ LONG, "", "x" })
    child.api.nvim_win_set_cursor(0, { 3, 0 })
    for k, v in pairs(case.wo or {}) do
      child.wo[k] = v
    end
    for columns = 12, 30, full and 1 or 3 do
      child.o.columns = columns
      local res = child.lua(
        [[
        local line, t = ...
        vim.wait(500, function() vim.cmd("redraw!") return icon_space.measure(1, t).gap == 2 end, 5)
        local bad, last = nil, { 0, 0 }
        local i = t
        while i < #line do
          local ch = vim.fn.strcharpart(line:sub(i + 1), 0, 1)
          local p = vim.fn.screenpos(0, 1, i + 1)
          local here = { p.row, p.curscol }
          if ch ~= " " and vim.fn.screenstring(p.row, p.curscol) ~= ch then
            bad = ("знак %q в байте %d не виден: в клетке %d:%d — %q"):format(ch, i, p.row, p.curscol, vim.fn.screenstring(p.row, p.curscol))
            break
          end
          if here[1] < last[1] or (here[1] == last[1] and here[2] <= last[2]) then
            bad = ("знак в байте %d стоит не после предыдущего"):format(i)
            break
          end
          last = here
          i = i + #ch
        end
        return { bad = bad, first = icon_space.measure(1, t) }
      ]],
        { LONG, LONG_T }
      )
      eq({ columns = columns, bad = res.bad }, { columns = columns })
      if not res.first.err then
        eq({ columns = columns, gap = res.first.gap }, { columns = columns, gap = 2 })
      end
    end
  end
end

-- Курсор и выделение по тексту с настройкой: движения дают те же байты, что без плагина, курсор на
-- тексте пункта стоит на клетке своего знака; вставка в начало текста и undo оставляют ровно 2 клетки.
T["движения курсора и выделение по тексту выноски с настройкой — как без плагина"] = function()
  local lines = { "- !! alpha beta,gamma end", "", "- ! x" }
  local keys = {
    "0",
    "w",
    "w",
    "w",
    "e",
    "e",
    "b",
    "$",
    "^",
    "l",
    "l",
    "l",
    "l",
    "h",
    "f,",
    "F!",
    "ge",
    "W",
    "B",
  }
  child.boot(10, 60)
  child.edit(lines)
  local function walk()
    return child.lua(
      [[
      local keys = ...
      vim.api.nvim_win_set_cursor(0, { 1, 0 })
      local out = {}
      for _, k in ipairs(keys) do
        vim.cmd("normal! " .. vim.keycode(k))
        vim.cmd("redraw!")
        local c = vim.api.nvim_win_get_cursor(0)
        local line = vim.api.nvim_get_current_line()
        local ch = vim.fn.strcharpart(line:sub(c[2] + 1), 0, 1)
        local p = vim.fn.screenpos(0, c[1], c[2] + 1)
        -- знак текста пункта (с байта 5) курсор показывает в его клетке; маркер и символ — забота #4
        local shown = c[2] < 5 or vim.fn.screenstring(p.row, p.curscol) == ch
        out[#out + 1] = { key = k, col = c[2], shown = shown }
      end
      vim.api.nvim_win_set_cursor(0, { 1, 0 })
      vim.cmd("normal! fbviw\"zy")
      out[#out + 1] = { key = "viw", text = vim.fn.getreg("z") }
      vim.cmd("normal! \27")
      return out
    ]],
      { keys }
    )
  end
  local want = walk()
  child.setup_space(
    { ["!!"] = { name = "Twice", icon = "🔥" }, ["!"] = { name = "Bang", icon = "✓" } },
    true
  )
  child.lua(
    "vim.wait(500, function() vim.cmd('redraw!') return icon_space.measure(3, 4).gap == 2 end, 5)"
  )
  eq(walk(), want)
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), lines)

  -- вставка в начало текста пункта, undo, redo, дописывание: сдвиг следует за выноской
  local function gap_after(keys_, want_line)
    child.api.nvim_win_set_cursor(0, { 1, 5 })
    child.type_keys(keys_)
    child.api.nvim_win_set_cursor(0, { 3, 0 })
    eq(child.api.nvim_buf_get_lines(0, 0, 1, false)[1], want_line)
    local m =
      child.lua("return icon_space.settle(...)[1]", { { { lnum = 1, t = 5, icon = "🔥" } }, 2 })
    eq(S.report(keys_, m, "🔥", 2), S.expected(keys_, "🔥", 2))
  end
  gap_after("iX<Esc>", "- !! Xalpha beta,gamma end")
  gap_after("u", lines[1])
  gap_after("<C-r>", "- !! Xalpha beta,gamma end")
  gap_after("x", "- !! alpha beta,gamma end")
  gap_after("A!<Esc>", "- !! alpha beta,gamma end!")
end

-- Правки и undo с настройкой: после каждой правки настоящим вводом (каждая — свой шаг отмены) экран
-- окна и число своих меток равны раскраске того же текста с нуля; виртуальная клетка следует за
-- выноской, мусора нет. Без настройки то же держит ядро (К5, test_edits).
-- Подсветка tree-sitter и syntax в обоих буферах выключена: на экране сравнивается только наше.
local EDIT_DOC = {
  "- ! alpha",
  "- !! beta",
  "",
  "- -> gamma",
  "  - \\+ nested",
  "",
  "> - ! quoted",
  "1. !! ordered",
  "просто строка",
}
local OPS = {
  "x",
  "dw",
  "dd",
  "p",
  "P",
  "J",
  "u",
  "u",
  "<C-r>",
  "o- !! new<Esc>",
  "O1. \\+ y<Esc>",
  "i! <Esc>",
  "i!<Esc>",
  "a <Esc>",
  "i\\<Esc>",
  "I- <Esc>",
  "cw-><Esc>",
  "o```<Esc>",
  "yyp",
  ">>",
  "<<",
  "r!",
  "~",
}

local function chain(seed, steps)
  local r = gen.rng(seed)
  child.boot(30, 50)
  child.setup_space({
    ["!"] = { name = "Bang", icon = "✓" },
    ["!!"] = { name = "Twice", icon = "🔥" },
    ["->"] = { name = "Arrow", icon = "→" },
    ["+"] = { name = "Plus", icon = "中" },
  }, true)
  child.edit(EDIT_DOC)
  child.lua("icon_space.plain_buffers = true; icon_space.plain(0)")
  child.fn.setreg('"', "- !! из регистра\n", "l")
  -- предпосылка: настройка действует — у первой выноски клеток 2 (иначе цепочка сверяет только ядро)
  child.api.nvim_win_set_cursor(0, { #EDIT_DOC, 0 })
  local m = child.lua(
    "return icon_space.settle(...)[1]",
    { { { lnum = 1, t = 4, icon = "✓", gap = 2 } } }
  )
  if m.gap ~= 2 then
    return ("открытие: у %q клеток %s, а не 2"):format(
      EDIT_DOC[1],
      tostring(m.gap)
    )
  end
  local err = child.lua("return icon_space.converged() or false")
  if err then
    return "открытие: " .. err
  end
  for step = 1, steps do
    local n = child.api.nvim_buf_line_count(0)
    local row = r.int(n)
    local len = #child.api.nvim_buf_get_lines(0, row - 1, row, false)[1]
    child.api.nvim_win_set_cursor(0, { row, len > 0 and r.int(len) - 1 or 0 })
    local op = r.pick(OPS)
    child.type_keys(op)
    err = child.lua("return icon_space.converged() or false")
    if err then
      local doc = table.concat(child.api.nvim_buf_get_lines(0, 0, -1, false), "⏎\n")
      return ("шаг %d (%q в %d): %s\n--- документ ---\n%s"):format(
        step,
        op,
        row,
        err,
        doc
      )
    end
  end
end

T["правки и undo настоящим вводом с настройкой: экран и свои метки равны раскраске с нуля"] = function()
  local base = tonumber(vim.env.MD_CALLOUTS_SEED) or 5100
  local chains, steps = full and 200 or 1, full and 50 or 8
  for seed = base, base + chains - 1 do
    local err = chain(seed, steps)
    if err then
      error(("зерно %d (повтор: MD_CALLOUTS_SEED=%d): %s"):format(seed, seed, err), 0)
    end
  end
end

return T
