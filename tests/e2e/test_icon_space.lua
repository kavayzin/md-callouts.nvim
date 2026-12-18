-- Пробел после иконки (#5). Закон экрана: между иконкой и текстом выноски ровно одна клетка, а с
-- включённой настройкой — ровно две, и текст сдвинут вправо ровно на одну клетку. Буфер не меняется.
-- При conceallevel 0 и 1 к ним прибавляется остаток записи символа (ячейки после первой) — столько же без
-- настройки и с ней.
-- Закон держится для символов длиной 1–3 и с экранированием, иконок шириной 1 и 2, рядом с
-- render-markdown и markview, в узком окне с переносом, при движениях курсора и после цепочек правок.
-- Замер — по ячейкам окна (tests/e2e/icon_space.lua): способ рисования тестам не виден.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local S = require("e2e.icon_space")
local gen = require("exam.gen")
local full = require("exam.child").full
local child = S.child()

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

-- Символы критерия 1: длина 1, 2, 2 и экранированный `\+` (символ `+`).
local WORDS = { "!", "!!", "->", "\\+" }
local function kinds(icon_of)
  return {
    ["!"] = { name = "Bang", icon = icon_of("!") },
    ["!!"] = { name = "Twice", icon = icon_of("!!") },
    ["->"] = { name = "Arrow", icon = icon_of("->") },
    ["+"] = { name = "Plus", icon = icon_of("+") },
  }
end
local function symbol(word)
  return (word:gsub("\\(%p)", "%1"))
end

local DOC = {
  "# Список",
  "",
  "- ! alpha один",
  "- !! beta два",
  "- -> gamma три",
  "- \\+ delta четыре",
  "  - !! nested",
  "",
  "> - -> quoted",
  "",
  "1. ! ordered",
  "",
  "2) \\+ paren",
  "",
  "- обычный пункт",
}
-- Строки выносок DOC: { lnum, t, word }.
local function callouts(lines)
  local out = {}
  for i, l in ipairs(lines) do
    for _, w in ipairs(WORDS) do
      local pat = "^[ >]*[-*+%d][.)]? " .. vim.pesc(w) .. " "
      local s, e = l:find(pat)
      if s then
        out[#out + 1] = { lnum = i, t = e, word = w }
      end
    end
  end
  return out
end
local ROWS = callouts(DOC)

-- Сосед: настоящий плагин из .deps (bin/deps), до нашего setup.
local function load_neighbour(name)
  child.lua(
    [[
    local root, name = vim.fn.getcwd(), ...
    vim.opt.rtp:prepend(root .. "/.deps/" .. name .. ".nvim")
    vim.cmd("runtime! plugin/" .. name .. ".lua")
    require(name).setup({})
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
        n = n + #vim.api.nvim_buf_get_extmarks(0, id, { 2, 0 }, { 6, -1 }, {})
      end
    end
    return n
  ]])
end

-- Один прогон: setup с настройкой on, документ :edit, замер всех выносок после сходимости.
local function run(icon_of, on, neighbour, conceal)
  child.boot(24, 60)
  child.o.signcolumn = "no"
  if neighbour then
    load_neighbour(neighbour)
  end
  child.setup_space(kinds(icon_of), on)
  child.edit(DOC)
  if conceal then
    child.wo.conceallevel = conceal
  end
  child.api.nvim_win_set_cursor(0, { #DOC, 0 })
  local rows = {}
  for i, r in ipairs(ROWS) do
    rows[i] = { lnum = r.lnum, t = r.t, icon = icon_of(symbol(r.word)) }
  end
  local res = child.lua("return icon_space.settle(...)", { rows, S.gap(on) })
  return res, child.api.nvim_buf_get_lines(0, 0, -1, false)
end

local function check(icon_of, neighbour, conceal)
  local off, buf_off = run(icon_of, false, neighbour, conceal)
  if neighbour then
    eq(
      { neighbour = neighbour, draws = neighbour_marks() > 0 },
      { neighbour = neighbour, draws = true }
    )
  end
  local on, buf_on = run(icon_of, true, neighbour, conceal)
  if neighbour then
    eq(
      { neighbour = neighbour, draws = neighbour_marks() > 0 },
      { neighbour = neighbour, draws = true }
    )
  end
  eq(buf_off, DOC)
  eq(buf_on, DOC)
  for i, r in ipairs(ROWS) do
    local icon = icon_of(symbol(r.word))
    local what = ("строка %d %q"):format(r.lnum, DOC[r.lnum])
    eq(
      S.report(what .. ", выключено", off[i], icon, 1),
      S.expected(what .. ", выключено", icon, 1)
    )
    eq(
      S.report(what .. ", включено", on[i], icon, 2),
      S.expected(what .. ", включено", icon, 2)
    )
    eq(
      { what = what, shift = on[i].row == off[i].row and on[i].col - off[i].col },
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
-- tree-sitter, и его запрос прячет косую экранирования при conceallevel 2 и 3: `\+` на экране — `+`.
local AROUND = {
  { name = "" },
  { name = " — conceallevel 1", conceal = 1 },
  { name = " — conceallevel 2", conceal = 2 },
  { name = " — conceallevel 3", conceal = 3 },
  { name = " — рядом с render-markdown", neighbour = "render-markdown" },
  { name = " — рядом с markview", neighbour = "markview" },
}

for _, a in ipairs(AROUND) do
  for _, ic in ipairs(ICONS) do
    T[("между иконкой %s и текстом ровно 1 клетка, с настройкой ровно 2%s"):format(
      ic[1],
      a.name
    )] = function()
      check(ic[2], a.neighbour or false, a.conceal)
    end
  end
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
        lines[#lines + 1] = marker .. gap .. word .. " " .. r.pick(TEXTS)
        rows[#rows + 1] = {
          lnum = #lines,
          t = #marker + #gap + #word + 1,
          icon = icon,
          icon_end = #marker + #gap + 1,
        }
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

local function law(seed)
  local d = random_doc(seed)
  local res = {}
  for _, on in ipairs({ false, true }) do
    child.boot(40, 60)
    child.o.ambiwidth = d.ambiwidth
    child.setup_space(d.kinds, on)
    child.edit(d.lines)
    child.wo.conceallevel = d.conceal
    child.api.nvim_win_set_cursor(0, { #d.lines, 0 })
    local rows = {}
    for i, r in ipairs(d.rows) do
      rows[i] = { lnum = r.lnum, t = r.t, icon = r.icon }
    end
    res[on] = child.lua("return icon_space.settle(...)", { rows, S.gap(on) })
    if not vim.deep_equal(child.api.nvim_buf_get_lines(0, 0, -1, false), d.lines) then
      return "буфер изменён"
    end
  end
  for i, r in ipairs(d.rows) do
    for _, on in ipairs({ false, true }) do
      local m = res[on][i]
      if m.err or m.gap ~= S.gap(on) or m.icon ~= r.icon then
        return ("строка %q, ambiwidth=%s, conceallevel=%d, настройка %s: клеток %s, иконка %q (ждали %d и %q)%s\n%s"):format(
          d.lines[r.lnum],
          d.ambiwidth,
          d.conceal,
          tostring(on),
          tostring(m.gap),
          tostring(m.icon),
          S.gap(on),
          r.icon,
          m.err and (", " .. m.err) or "",
          tostring(m.screen)
        )
      end
      -- иконка кончается в первой ячейке записи символа
      if m.icon_end ~= r.icon_end then
        return ("строка %q, conceallevel=%d, настройка %s: иконка кончается в столбце %d, а не %d\n%s"):format(
          d.lines[r.lnum],
          d.conceal,
          tostring(on),
          m.icon_end,
          r.icon_end,
          m.screen
        )
      end
    end
    if res[true][i].row == res[false][i].row and res[true][i].col - res[false][i].col ~= 1 then
      return ("строка %q: с настройкой текст сдвинут на %d клеток, а не на 1"):format(
        d.lines[r.lnum],
        res[true][i].col - res[false][i].col
      )
    end
  end
end

T["закон на случайных документах: ровно 1 и ровно 2 клетки для любых символов и ширин иконки"] = function()
  local base = tonumber(vim.env.MD_CALLOUTS_SEED) or 5005
  local count = full and 300 or 12
  for seed = base, base + count - 1 do
    local err = law(seed)
    if err then
      error(("зерно %d (повтор: MD_CALLOUTS_SEED=%d): %s"):format(seed, seed, err), 0)
    end
  end
end

-- Перенос строки в узком окне: весь текст пункта виден по своим клеткам, по порядку, ничего не съедено;
-- на строке экрана с иконкой между ней и текстом ровно 2 клетки (и остаток записи). Ширины окна перебирают
-- все положения зазора относительно края.
local LONG = "- !! alpha beta gamma delta epsilon zeta eta theta"
local LONG_T = 5
for _, case in ipairs({
  { name = "wrap" },
  {
    name = "wrap, linebreak, breakindent, showbreak",
    wo = { linebreak = true, breakindent = true, showbreak = ">>" },
  },
}) do
  T["перенос в узком окне с настройкой: текст виден целиком, " .. case.name] = function()
    child.boot(20, 40)
    child.setup_space({ ["!!"] = { name = "Twice", icon = "🔥" } }, true)
    child.edit({ LONG, "", "x" })
    child.api.nvim_win_set_cursor(0, { 3, 0 })
    for k, v in pairs(case.wo or {}) do
      child.wo[k] = v
    end
    for columns = 12, 30 do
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

-- Правки и undo: после каждой правки настоящим вводом (каждая — свой шаг отмены) экран окна и число
-- своих меток равны раскраске того же текста с нуля; сдвиг следует за выноской, мусора нет.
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
  }, seed % 2 == 1 or r.chance(0.5))
  child.edit(EDIT_DOC)
  child.lua("icon_space.plain_buffers = true; icon_space.plain(0)")
  child.fn.setreg('"', "- !! из регистра\n", "l")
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

T["правки и undo настоящим вводом: экран и свои метки равны раскраске с нуля"] = function()
  local base = tonumber(vim.env.MD_CALLOUTS_SEED) or 5100
  local chains, steps = full and 200 or 6, full and 50 or 25
  for seed = base, base + chains - 1 do
    local err = chain(seed, steps)
    if err then
      error(("зерно %d (повтор: MD_CALLOUTS_SEED=%d): %s"):format(seed, seed, err), 0)
    end
  end
end

return T
