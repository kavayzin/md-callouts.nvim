-- #4. Исходный символ при правке: на строке курсора и во всех строках окна в режимах из настройки
-- (по умолчанию — вставка) иконка снята и виден исходный символ; цвет выноски остаётся. Каждое окно
-- снимает иконку на своей строке курсора. Проверка — ячейки экрана дочернего Neovim:
--   - строка, где иконка снята, по знакам равна той же строке до setup (виден исходный текст);
--   - строка выноски, где иконка не снята, несёт иконку и по знакам отличается от исходной;
--   - прочие строки окна — как до setup.
-- Кадр снимается без принудительной перерисовки: что Neovim нарисовал после ввода, то и видно
-- (снятие, отложенное таймером, или забытая прежняя строка курсора — мусор на экране).
-- Настройка показа — opts.reveal = { cursor_line = <bool>, modes = { <mode()>... } }: имена — предложение
-- research #4 (вопрос владельцу в сдаче), живут только в REVEAL ниже и в test_reveal_law.lua.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local child = require("exam.child").new()

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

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

T["строка курсора: иконка снята, виден исходный символ; на остальных строках — иконки"] = function()
  boot()
  local before = grab()
  setup(nil)
  for _, l in ipairs({ 1, 2, 3, 4, 5, 6 }) do
    child.type_keys(l .. "G")
    check(before, grab(), rows(), only(l), "курсор в строке " .. l)
  end
end

-- Снятая иконка показывает исходные ячейки так, как их рисует окно: табы и пробелы с 'list'.
T["строка курсора с list и listchars: исходные ячейки — как без плагина"] = function()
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

T["движение курсора: прежняя строка снова с иконкой в том же кадре, без мусора"] = function()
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

T["на строке курсора цвет выноски остаётся, текст сдвинут не больше разницы ширин символа и иконки"] = function()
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
    eq({ line = l, shift_ok = math.abs(c_icon - c_src) <= room }, { line = l, shift_ok = true })
    eq(
      { line = l, color_kept = shown.attr[r][c_src] == icons.attr[r][c_icon] },
      { line = l, color_kept = true }
    )
    eq({ line = l, colored = shown.attr[r][c_src] ~= plain_attr }, { line = l, colored = true })
    eq({ line = l, source = str(shown.text[r]) }, { line = l, source = str(before.text[r]) })
  end
end

T["вставка (умолчание): иконки сняты во всех строках окна, после Esc вернулись"] = function()
  boot()
  local before = grab()
  setup(nil)
  child.type_keys("3G")
  child.type_keys("i")
  check(before, grab(), rows(), all, "i")
  child.type_keys("<Down>")
  check(before, grab(), rows(), all, "<Down> во вставке")
  child.type_keys("<Esc>")
  check(before, grab(), rows(), only(4), "<Esc>")
  child.type_keys("A", "<Esc>")
  check(before, grab(), rows(), only(4), "A, <Esc>")
end

T["выход из вставки по <C-c>, через :normal и :stopinsert — иконки вернулись"] = function()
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

-- CursorMoved не приходит, если в окне сменился буфер, а позиция курсора совпала с прежней.
T["новый буфер в окне, курсор поставлен API на прежнюю позицию: снята строка курсора нового буфера"] = function()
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

T["замена R снимает иконки, если R в списке режимов; вставка вне списка — только строка курсора"] = function()
  boot()
  local before = grab()
  setup(REVEAL(true, { "R" }))
  child.type_keys("2G", "R")
  check(before, grab(), rows(), all, "R")
  child.type_keys("<Esc>")
  check(before, grab(), rows(), only(2), "R, <Esc>")
  child.type_keys("i")
  check(before, grab(), rows(), only(2), "i вне списка")
  child.type_keys("<Esc>")
end

T["пустой список режимов: во вставке и замене снята только строка курсора"] = function()
  boot()
  local before = grab()
  setup(REVEAL(true, {}))
  child.type_keys("2G", "i")
  check(before, grab(), rows(), only(2), "i")
  child.type_keys("<Esc>", "R")
  check(before, grab(), rows(), only(2), "R")
  child.type_keys("<Esc>")
end

T["показ на строке курсора выключен: иконка на строке курсора, во вставке сняты все"] = function()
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

T["выделение и командная строка по умолчанию не снимают иконки других строк"] = function()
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

T["два окна одного буфера: каждое снимает иконку на своей строке курсора"] = function()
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
end

T["вставка в одном из двух окон снимает иконки только в нём"] = function()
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

T["чужие опции conceallevel и concealcursor обоих окон не меняются при движении и смене режима"] = function()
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
    eq({ after = table.concat(keys), opts = opts() }, { after = table.concat(keys), opts = was })
  end
end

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

local function neighbour_run(ours)
  child.boot(20, 60)
  child.lua([[
    local root = vim.fn.getcwd()
    vim.opt.rtp:prepend(root .. "/.deps/render-markdown.nvim")
    vim.cmd("runtime! plugin/render-markdown.lua")
    require("render-markdown").setup({})
    vim.o.conceallevel, vim.o.concealcursor = 2, ""
  ]])
  if ours then
    setup(nil)
  end
  child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
  child.bo.filetype = "markdown"
  local snaps = {}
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
  end
  return snaps
end

T["render-markdown и conceallevel = 2: чужие метки и опции при движении и смене режима — как без нас"] = function()
  local without = neighbour_run(false)
  local with = neighbour_run(true)
  eq(#with, #without)
  for i = 1, #with do
    eq(with[i], without[i])
  end
end

T["на строке курсора рядом с render-markdown виден исходный символ, на соседней — иконка"] = function()
  neighbour_run(true)
  child.lua(HELPERS)
  child.type_keys("1G")
  local g = grab()
  local rws = rows()
  local r1, r3 = str(g.text[rws[1]]), str(g.text[rws[3]])
  eq(
    { source = r1:find("! купить", 1, true) ~= nil, screen = r1 },
    { source = true, screen = r1 }
  )
  eq({ icon = r3:find("🔥", 1, true) ~= nil, screen = r3 }, { icon = true, screen = r3 })
end

return T
