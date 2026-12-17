-- #4. Исходный символ при правке (снятие иконки): на строке курсора каждого окна и во всех строках
-- текущего окна в режимах из настройки (по умолчанию — вставка) иконку окно не рисует, виден исходный
-- символ в цвете вида. Каждое окно снимает иконку на своей строке курсора, неактивное тоже.
-- Решения владельца 7812335305 (настройка, режимы — начало mode(), умолчание { "i" }, неактивное окно)
-- и 7814882225 (иконку на снятой строке не рисуем, маски нет: место — draw_line.run ядра #2).
-- Иконка ядра — рисование по окну (К3, tests/exam/probe.lua): в метках её нет, поэтому всё сверяется
-- только по ячейкам экрана дочернего Neovim:
--   - строка, где иконка снята, по знакам равна той же строке до setup (виден исходный текст);
--   - строка выноски, где иконка не снята, несёт иконку и по знакам отличается от исходной;
--   - прочие строки окна — как до setup.
-- Кадр снимается без принудительной перерисовки: что Neovim нарисовал после ввода, то и видно
-- (снятие, отложенное таймером, или забытая прежняя строка курсора — мусор на экране).
-- Настройка — opts.reveal = { cursor_line = <bool>, modes = { <начало mode()>... } }; имена живут
-- только в REVEAL ниже и в test_reveal_law.lua.
-- Быстрый срез (bin/check) — по кейсу на правило (FAST), полный объём — bin/exam.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

-- К2: ошибки дочернего Neovim роняют кейс (exam.hooks), дочерний Neovim — свой на кейс (boot).
local T = MiniTest.new_set({ hooks = exam.hooks(child) })

-- Кейс полного объёма или быстрого среза: fast — кейс единственный на своё правило.
local function add(name, fast, fn)
  if fast or exam.full then
    T[name] = fn
  end
end

local LINES = {
  "- ! купить молоко",
  "- обычный пункт",
  "- ? спросить",
  "  - !! срочно",
  "> - \\+ решено",
  "1.\t! с табом",
}
-- выноски: строка (с 1) → слово текста после символа
local CALLOUTS = {
  [1] = "купить",
  [3] = "спросить",
  [4] = "срочно",
  [5] = "решено",
  [6] = "с",
}
local PLAIN = 2
-- иконки шириной 1 и 2; символ «+» записан экранированно (решение владельца 7809742004)
local KINDS = {
  ["!"] = { name = "Bang", icon = "✓" },
  ["?"] = { name = "Ask", icon = "🔥" },
  ["!!"] = { name = "Urgent", icon = "Ж" },
  ["+"] = { name = "Done", icon = "✚" },
}

-- Настройка показа исходного символа; nil — умолчание плагина.
local function REVEAL(cursor_line, modes)
  return { cursor_line = cursor_line, modes = modes }
end

-- В дочернем Neovim: знаки и атрибуты ячеек экрана без последней строки (там режим и команды).
local HELPERS = [[
  _G.rv = {}
  function rv.grab()
    local text, attr = {}, {}
    for r = 1, vim.o.lines - 1 do
      text[r], attr[r] = {}, {}
      for c = 1, vim.o.columns do
        text[r][c] = vim.fn.screenstring(r, c)
        attr[r][c] = vim.fn.screenattr(r, c)
      end
    end
    return { text = text, attr = attr }
  end
  -- Экранная строка строки буфера lnum в окне win (окна — друг под другом, строки не переносятся).
  function rv.rows(win)
    local out = {}
    for l = 1, vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win)) do
      out[l] = vim.fn.screenpos(win, l, 1).row
    end
    return out
  end
]]

local function boot(lines, columns)
  child.boot(lines or 16, columns or 40)
  child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
  child.bo.filetype = "markdown"
  child.lua(HELPERS)
end

local function setup(reveal)
  child.lua([[require("md_callouts").setup(...)]], { { kinds = KINDS, reveal = reveal } })
end

local function grab()
  return child.lua("return rv.grab()")
end

local function rows(win)
  return child.lua("return rv.rows(...)", { win or child.api.nvim_get_current_win() })
end

local function str(cells)
  return table.concat(cells)
end

-- Первая ячейка, с которой на экранной строке начинается word.
local function col_of(cells, word)
  for c = 1, #cells do
    if vim.startswith(table.concat(cells, "", c), word) then
      return c
    end
  end
end

-- Сверка окна: before — снимок до setup, rws — экранные строки окна, revealed(l) — снята ли иконка
-- в строке l. Сообщение называет строку буфера, состояние и обе экранные строки.
local function check(before, after, rws, revealed, what)
  for l = 1, #LINES do
    local r = rws[l]
    local was, now = str(before.text[r]), str(after.text[r])
    local case = { what = what, line = l, screen = now }
    if CALLOUTS[l] and not revealed(l) then
      local kind = LINES[l]:match("^[>%s]*[-*+%d.)]+%s+\\?(%S+)")
      local icon = KINDS[kind].icon
      eq(
        vim.tbl_extend(
          "force",
          case,
          { icon = now:find(icon, 1, true) ~= nil, source = now == was }
        ),
        vim.tbl_extend("force", case, { icon = true, source = false })
      )
    else
      eq(case, vim.tbl_extend("force", case, { screen = was }))
    end
  end
end

local function only(lnum)
  return function(l)
    return l == lnum
  end
end
local function all()
  return true
end
local function none()
  return false
end

-- Строка буфера lnum в окне win видна на экране с подстрокой text (сверка без снимка «до»).
local function shows(win, lnum, text)
  return child.lua(
    [[
    local win, lnum, text = ...
    local row = vim.fn.screenpos(win, lnum, 1).row
    local s = {}
    for c = 1, vim.o.columns do s[c] = vim.fn.screenstring(row, c) end
    return table.concat(s):find(text, 1, true) ~= nil
  ]],
    { win, lnum, text }
  )
end

add(
  "строка курсора: иконка снята, виден исходный символ; на остальных строках — иконки",
  true,
  function()
    boot()
    local before = grab()
    setup(nil)
    for _, l in ipairs({ 1, 2, 3, 4, 5, 6 }) do
      child.type_keys(l .. "G")
      check(before, grab(), rows(), only(l), "курсор в строке " .. l)
    end
  end
)

-- Снятая строка — то, что окно рисует само: табы и пробелы зазора с 'list' — его listchars.
add(
  "строка курсора с list и listchars: исходные ячейки — как без плагина",
  false,
  function()
    boot()
    child.lua([[
    vim.wo.list = true
    vim.wo.listchars = "tab:>-,space:·,multispace:·+,nbsp:+,trail:~,eol:$"
  ]])
    -- два пробела в зазоре — multispace
    child.api.nvim_buf_set_lines(0, 0, 1, false, { "-  ! купить молоко" })
    local before = grab()
    setup(nil)
    for _, l in ipairs({ 1, 3, 5, 6 }) do
      child.type_keys(l .. "G")
      check(before, grab(), rows(), only(l), "list, курсор в строке " .. l)
    end
  end
)

add(
  "движение курсора: прежняя строка снова с иконкой в том же кадре, без мусора",
  false,
  function()
    boot()
    local before = grab()
    setup(nil)
    child.type_keys("gg")
    local path = { "j", "j", "j", "j", "j", "k", "k", "k", "k", "k", "G", "gg", "4G", "3j", "5k" }
    for _, key in ipairs(path) do
      child.type_keys(key)
      local l = child.fn.line(".")
      check(
        before,
        grab(),
        rows(),
        only(l),
        "после " .. key .. ", курсор в строке " .. l
      )
    end
  end
)

-- Решение владельца 7811327349, п. 1: исходный символ на снятой строке — в цвете вида, как текст.
add(
  "на строке курсора символ и текст — в цвете вида, текст сдвинут не больше разницы ширин символа и иконки",
  true,
  function()
    boot()
    local before = grab()
    setup(nil)
    local rws = rows()
    child.type_keys(PLAIN .. "G")
    local icons = grab()
    local plain_attr = icons.attr[rws[PLAIN]][col_of(icons.text[rws[PLAIN]], "обычный")]
    for l, word in pairs(CALLOUTS) do
      child.type_keys(l .. "G")
      local shown = grab()
      local r = rws[l]
      local c_icon, c_src = col_of(icons.text[r], word), col_of(shown.text[r], word)
      local kind = LINES[l]:match("^[>%s]*[-*+%d.)]+%s+\\?(%S+)")
      local sym = LINES[l]:match("^[>%s]*[-*+%d.)]+%s+(%S+)")
      local room = math.abs(vim.fn.strdisplaywidth(sym) - vim.fn.strdisplaywidth(KINDS[kind].icon))
      eq({ line = l, source = str(shown.text[r]) }, { line = l, source = str(before.text[r]) })
      eq({ line = l, shift_ok = math.abs(c_icon - c_src) <= room }, { line = l, shift_ok = true })
      eq(
        { line = l, color_kept = shown.attr[r][c_src] == icons.attr[r][c_icon] },
        { line = l, color_kept = true }
      )
      eq({ line = l, colored = shown.attr[r][c_src] ~= plain_attr }, { line = l, colored = true })
      -- символ без косой: tree-sitter его не красит, ячейки символа — в цвете текста выноски
      if sym == kind then
        local c_sym = col_of(shown.text[r], sym .. " " .. word)
        eq(
          { line = l, symbol_colored = shown.attr[r][c_sym] == shown.attr[r][c_src] },
          { line = l, symbol_colored = true }
        )
      end
    end
  end
)

-- Решение владельца 7812335305, п. 2: режим — начало mode(); niI (<C-o> из вставки) — не «i».
add(
  "вставка (умолчание): сняты все строки окна; <C-o> из вставки — не вставка; после Esc вернулись",
  true,
  function()
    boot()
    local before = grab()
    setup(nil)
    child.type_keys("3G")
    child.type_keys("i")
    check(before, grab(), rows(), all, "i")
    child.type_keys("<Down>")
    check(before, grab(), rows(), all, "<Down> во вставке")
    child.type_keys("<C-o>")
    eq(child.api.nvim_get_mode().mode, "niI")
    check(before, grab(), rows(), only(4), "<C-o> (niI)")
    child.type_keys("<Esc>")
    check(before, grab(), rows(), all, "снова вставка после <C-o><Esc>")
    child.type_keys("<Esc>")
    check(before, grab(), rows(), only(4), "<Esc>")
    child.type_keys("A", "<Esc>")
    check(before, grab(), rows(), only(4), "A, <Esc>")
  end
)

add(
  "выход из вставки по <C-c>, через :normal и :stopinsert — иконки вернулись",
  false,
  function()
    boot()
    local before = grab()
    setup(nil)
    child.type_keys("2G", "i", "<C-c>")
    check(before, grab(), rows(), only(2), "i, <C-c>")
    child.type_keys(":normal! A<CR>")
    check(before, grab(), rows(), only(2), ":normal! A")
    child.type_keys(":startinsert<CR>")
    check(before, grab(), rows(), all, ":startinsert")
    child.type_keys("<C-o>:stopinsert<CR>")
    check(before, grab(), rows(), only(2), ":stopinsert")
  end
)

-- CursorMoved не приходит, если в окне сменился буфер, а позиция курсора совпала с прежней.
add(
  "новый буфер в окне, курсор поставлен API на прежнюю позицию: снята строка курсора нового буфера",
  false,
  function()
    boot()
    local before = grab()
    setup(nil)
    child.type_keys("3G")
    child.lua([[
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local b = vim.api.nvim_create_buf(true, true)
    vim.api.nvim_buf_set_lines(b, 0, -1, false, lines)
    vim.api.nvim_win_set_buf(0, b)
    vim.bo[b].filetype = "markdown"
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
  ]])
    check(before, grab(), rows(), only(3), "новый буфер, курсор в строке 3")
  end
)

-- Решение владельца 7812335305, пп. 2–3: «R» — это R и Rv (gR); вставка вне списка не снимает.
add(
  "замена R и gR снимают иконки, если R в списке режимов; вставка вне списка — только строка курсора",
  true,
  function()
    boot()
    local before = grab()
    setup(REVEAL(true, { "R" }))
    child.type_keys("2G", "R")
    check(before, grab(), rows(), all, "R")
    child.type_keys("<Esc>")
    check(before, grab(), rows(), only(2), "R, <Esc>")
    child.type_keys("gR")
    eq(child.api.nvim_get_mode().mode, "Rv")
    check(before, grab(), rows(), all, "gR (Rv)")
    child.type_keys("<Esc>", "i")
    check(before, grab(), rows(), only(2), "i вне списка")
    child.type_keys("<Esc>")
  end
)

add(
  "пустой список режимов: во вставке и замене снята только строка курсора",
  false,
  function()
    boot()
    local before = grab()
    setup(REVEAL(true, {}))
    child.type_keys("3G", "i")
    check(before, grab(), rows(), only(3), "i")
    child.type_keys("<Esc>", "R")
    check(before, grab(), rows(), only(3), "R")
    child.type_keys("<Esc>")
  end
)

add(
  "показ на строке курсора выключен: иконка на строке курсора, во вставке сняты все",
  false,
  function()
    boot()
    local before = grab()
    setup(REVEAL(false, nil))
    child.type_keys("1G")
    check(before, grab(), rows(), none, "курсор в строке 1")
    child.type_keys("i")
    check(before, grab(), rows(), all, "i")
    child.type_keys("<Esc>")
    check(before, grab(), rows(), none, "<Esc>")
  end
)

add(
  "выделение и командная строка по умолчанию не снимают иконки других строк",
  false,
  function()
    boot()
    local before = grab()
    setup(nil)
    -- курсор кончает выделение на строке выноски: снята она одна, начало выделения — с иконкой
    child.type_keys("3G", "v", "j")
    check(before, grab(), rows(), only(4), "v, j")
    child.type_keys("<Esc>", ":")
    check(before, grab(), rows(), only(4), ":")
    child.type_keys("<Esc>")
  end
)

-- Два окна одного буфера друг под другом; курсор верхнего — в строке 1, нижнего — в строке 3.
local function two_windows()
  boot(20, 40)
  child.cmd("split")
  local top, bottom = child.fn.win_getid(1), child.fn.win_getid(2)
  local before = grab()
  setup(nil)
  child.api.nvim_set_current_win(bottom)
  child.type_keys("3G")
  child.api.nvim_set_current_win(top)
  child.type_keys("1G")
  return top, bottom, before
end

-- Решение владельца 7812335305, п. 4: неактивное окно тоже снимает иконку на своей строке курсора
-- (иначе, чем скрытие Neovim: оно открывается строкой курсора только текущего окна — К3).
add(
  "два окна одного буфера: каждое, и неактивное, снимает иконку на своей строке курсора",
  true,
  function()
    local top, bottom, before = two_windows()
    local rt, rb = rows(top), rows(bottom)
    local g = grab()
    check(before, g, rt, only(1), "верхнее окно")
    check(before, g, rb, only(3), "нижнее окно")
    -- движение в нижнем окне не трогает верхнее
    child.api.nvim_set_current_win(bottom)
    child.type_keys("6G")
    g = grab()
    check(
      before,
      g,
      rt,
      only(1),
      "верхнее окно после движения в нижнем"
    )
    check(before, g, rb, only(6), "нижнее окно после движения")
    -- полная перерисовка всех окон: неактивное окно рисуется заново, его строка курсора снята
    child.cmd("redraw!")
    g = grab()
    check(
      before,
      g,
      rt,
      only(1),
      "верхнее (неактивное) окно после redraw!"
    )
    check(before, g, rb, only(6), "нижнее окно после redraw!")
    -- вставка в нижнем (текущем) окне снимает все его строки, верхнее не трогает и после redraw!
    child.type_keys("i")
    child.cmd("redraw!")
    g = grab()
    check(
      before,
      g,
      rt,
      only(1),
      "верхнее окно, вставка в нижнем, redraw!"
    )
    check(before, g, rb, all, "нижнее окно во вставке")
    child.type_keys("<Esc>")
  end
)

add(
  "вставка в одном из двух окон снимает иконки только в нём",
  false,
  function()
    local top, bottom, before = two_windows()
    local rt, rb = rows(top), rows(bottom)
    child.type_keys("i")
    local g = grab()
    check(before, g, rt, all, "верхнее окно во вставке")
    check(before, g, rb, only(3), "нижнее окно")
    -- полная перерисовка и правка строки 1 перерисовывают и нижнее окно: там снята только его строка 3
    child.cmd("redraw!")
    g = grab()
    check(before, g, rt, all, "верхнее окно во вставке после redraw!")
    check(before, g, rb, only(3), "нижнее окно после redraw!")
    child.type_keys("<End>", "x")
    check(
      before,
      grab(),
      rb,
      only(3),
      "нижнее окно после правки строки 1 во вставке"
    )
    child.type_keys("<BS>", "<Esc>")
    g = grab()
    check(before, g, rt, only(1), "верхнее окно после <Esc>")
    check(before, g, rb, only(3), "нижнее окно после <Esc>")
  end
)

-- Сверка опций без снятия пуста: шаг «i» заодно требует снятой строки выноски в текущем окне.
add(
  "чужие опции conceallevel и concealcursor обоих окон не меняются при движении и смене режима",
  true,
  function()
    boot(20, 40)
    child.lua([[
    vim.wo.conceallevel, vim.wo.concealcursor = 1, "nc"
    vim.cmd("split")
    vim.wo.conceallevel, vim.wo.concealcursor = 2, "n"
  ]])
    local function opts()
      return child.lua([[
      local out = {}
      for i, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        out[i] = { vim.wo[w].conceallevel, vim.wo[w].concealcursor }
      end
      return out
    ]])
    end
    local was = opts()
    setup(nil)
    for _, keys in ipairs({
      { "3G" },
      { "i" },
      { "<Esc>" },
      { "R" },
      { "<Esc>" },
      { "v", "j" },
      { "<Esc>" },
      { "<C-w>w" },
      { "i" },
      { "<C-c>" },
    }) do
      child.type_keys(unpack(keys))
      local after = table.concat(keys)
      eq({ after = after, opts = opts() }, { after = after, opts = was })
      if after == "i" then
        local win = child.api.nvim_get_current_win()
        eq(
          { after = after, revealed = shows(win, 1, "! купить") },
          { after = after, revealed = true }
        )
      end
    end
  end
)

-- Соседи и чужие опции: в окружении друга (conceallevel = 2, render-markdown) движение и смены
-- режима не меняют чужие опции окна и чужие метки: они те же, что у соседа без нашего плагина.
local SETTLE = [[
  local function others()
    local ours = vim.api.nvim_get_namespaces().md_callouts
    local marks = {}
    for name, id in pairs(vim.api.nvim_get_namespaces()) do
      if id ~= ours then
        for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, id, 0, -1, { details = true })) do
          local d = m[4]
          d.ns_id = nil
          marks[#marks + 1] = name .. " " .. m[2] .. ":" .. m[3] .. " " .. vim.inspect(d, { newline = "", indent = "" })
        end
      end
    end
    table.sort(marks)
    return marks
  end
  local last, stable = nil, 0
  for _ = 1, 100 do
    vim.cmd("redraw")
    vim.wait(30)
    local s = vim.inspect(others())
    stable = (s == last) and stable + 1 or 0
    last = s
    if stable >= 3 then
      return { marks = others(), opts = { vim.wo.conceallevel, vim.wo.concealcursor, vim.o.conceallevel } }
    end
  end
  error("чужие метки не успокоились за 3 с")
]]

-- Шаги и снимки; на шаге «1G» — ещё экран строк 1 (строка курсора) и 3.
local function neighbour_run(ours)
  child.boot(20, 60)
  child.lua([[
    local root = vim.fn.getcwd()
    vim.opt.rtp:prepend(root .. "/.deps/render-markdown.nvim")
    vim.cmd("runtime! plugin/render-markdown.lua")
    -- сосед без задержки: сверяем сосуществование, а не его тайминг (решение владельца 7811327349, п. 4)
    require("render-markdown").setup({ debounce = 0 })
    vim.o.conceallevel, vim.o.concealcursor = 2, ""
  ]])
  if ours then
    setup(nil)
  end
  child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
  child.bo.filetype = "markdown"
  child.lua(HELPERS)
  local snaps, screen = {}, nil
  for _, keys in ipairs({
    { "1G" },
    { "j" },
    { "3G" },
    { "i" },
    { "<Esc>" },
    { "R" },
    { "<Esc>" },
    { "G" },
  }) do
    child.type_keys(unpack(keys))
    snaps[#snaps + 1] = vim.tbl_extend("force", child.lua(SETTLE), { after = table.concat(keys) })
    if keys[1] == "1G" then
      local g, rws = grab(), rows()
      screen = { str(g.text[rws[1]]), str(g.text[rws[3]]) }
    end
  end
  return snaps, screen
end

add(
  "render-markdown и conceallevel = 2: на строке курсора исходный символ, на соседней — иконка; чужие метки и опции — как без нас",
  false,
  function()
    local without = neighbour_run(false)
    local with, screen = neighbour_run(true)
    eq(
      { source = screen[1]:find("! купить", 1, true) ~= nil, screen = screen[1] },
      { source = true, screen = screen[1] }
    )
    eq(
      { icon = screen[2]:find("🔥", 1, true) ~= nil, screen = screen[2] },
      { icon = true, screen = screen[2] }
    )
    eq(#with, #without)
    for i = 1, #with do
      eq(with[i], without[i])
    end
  end
)

-- Решение владельца 7816674996, п. 4: отказ настройки — ошибка вызова setup с текстом
-- (md_callouts, путь, значение), без следа в буфере. Предпосылка — верная настройка принята: иначе
-- отказ «поле reveal неизвестно» неотличим от проверки значений.
-- { поле, неверное значение, значение в тексте отказа (у элемента списка — сам элемент) }
local BAD_REVEAL = {
  { "reveal", true, true },
  { "cursor_line", "yes", "yes" },
  { "modes", "i", "i" },
  { "modes", { 7 }, 7 },
}

add(
  "неверная настройка reveal — отказ при setup с путём и значением, без следа в буфере",
  true,
  function()
    boot()
    local res = child.lua(
      [=[
    local bad = ...
    local out = {}
    local good = pcall(require("md_callouts").setup, { reveal = { cursor_line = false, modes = { "i", "R" } } })
    require("md_callouts").disable()
    for i, b in ipairs(bad) do
      local reveal = b[1] == "reveal" and b[2] or { [b[1]] = b[2] }
      local ok, err = pcall(require("md_callouts").setup, { reveal = reveal })
      local ns = vim.api.nvim_get_namespaces().md_callouts
      out[i] = {
        ok = ok,
        err = tostring(err),
        marks = ns and #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) or 0,
      }
    end
    return { good = good, list = out }
  ]=],
      { BAD_REVEAL }
    )
    eq({ good_accepted = res.good }, { good_accepted = true })
    for i, b in ipairs(BAD_REVEAL) do
      local r = res.list[i]
      local what = { field = b[1], value = vim.inspect(b[2]) }
      eq({ at = what, ok = r.ok }, { at = what, ok = false })
      eq({
        at = what,
        plugin = r.err:find("md_callouts", 1, true) ~= nil,
        path = r.err:find(b[1], 1, true) ~= nil,
        value = r.err:find(vim.inspect(b[3]), 1, true) ~= nil,
        marks = r.marks,
      }, { at = what, plugin = true, path = true, value = true, marks = 0 })
    end
  end
)

return T
