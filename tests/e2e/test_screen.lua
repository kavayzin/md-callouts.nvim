-- Э4 и критерий 3. Экран дочернего Neovim по ячейкам: иконка шириной 1 и 2 на месте символа
-- не сдвигает текст и не съедает пробел до текста. Ячейки до setup и после сравниваются целиком:
--   - иконка занимает ровно ячейки, кончающиеся ячейкой символа;
--   - левее иконки в зазоре между маркером и символом — прежние ячейки или пробелы;
--   - все прочие ячейки экрана (маркер, пробел после символа, текст, номера, другие строки) — прежние.
-- Зазор последней ячейкой экранной строки (узкое окно, решение оркестратора 1 по research #2):
-- текст не сдвигается, иконку шириной 2 обрезает край окна. Цвет — каждая ячейка текста выноски.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local child = require("exam.child").new()

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

local LINES = {
  "- ! abc def",
  "- abc def",
  "-\t? tab gap",
  "> 1. & quoted text",
  "   - @ indented",
}
-- выноски: { строка (с 1), байт начала зазора после маркера, байт символа (с 0) }
local CALLOUTS = { { 1, 1, 2 }, { 3, 1, 2 }, { 4, 4, 5 }, { 5, 4, 5 } }

-- Снимок ячеек окна и позиции зазоров и символов (screenpos — до setup).
local GRAB = [[
  local function grid()
    vim.cmd("redraw!")
    local text, attr = {}, {}
    for r = 1, vim.o.lines do
      text[r], attr[r] = {}, {}
      for c = 1, vim.o.columns do
        text[r][c] = vim.fn.screenstring(r, c)
        attr[r][c] = vim.fn.screenattr(r, c)
      end
    end
    return { text = text, attr = attr }
  end
]]

local function run(case, icon, lines, callouts)
  child.boot(10, case.columns or 30)
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines or LINES)
  child.bo.filetype = "markdown"
  return child.lua(GRAB .. [[
    local case, icon, callouts = ...
    for k, v in pairs(case.wo or {}) do vim.wo[k] = v end
    for k, v in pairs(case.o or {}) do vim.o[k] = v end
    -- группы видов экзамена — своим цветом, отличным от любой подсветки markdown (default = true
    -- в плагине их не перетирает)
    for _, k in pairs(require("exam.probe").KINDS) do
      vim.api.nvim_set_hl(0, "MdCallout" .. k.name, { fg = 0x123456, bg = 0xfedcba })
    end
    if case.cursor then vim.api.nvim_win_set_cursor(0, case.cursor) end
    local before = grid()
    local pos = {}
    for _, c in ipairs(callouts) do
      local gap = vim.fn.screenpos(0, c[1], c[2] + 1)
      local sym = vim.fn.screenpos(0, c[1], c[3] + 1)
      pos[#pos + 1] = { lnum = c[1], row = sym.row, gap = gap.col, sym = sym.col }
    end
    local kinds = {}
    for s, k in pairs(require("exam.probe").KINDS) do kinds[s] = { name = k.name, icon = icon } end
    require("md_callouts").setup({ kinds = kinds })
    if case.cursor then vim.api.nvim_win_set_cursor(0, case.cursor) end
    return { before = before, after = grid(), pos = pos, width = vim.fn.strdisplaywidth(icon) }
  ]], { case, icon, callouts or CALLOUTS })
end

local function check(res, icon)
  local b, a = res.before.text, res.after.text
  local allowed = {} -- [row][col] = "icon" | "gap"
  for _, p in ipairs(res.pos) do
    allowed[p.row] = allowed[p.row] or {}
    local first = p.sym - res.width + 1
    eq({ line = p.lnum, room = first >= p.gap }, { line = p.lnum, room = true })
    local cells = {}
    for c = first, p.sym do
      allowed[p.row][c] = "icon"
      cells[#cells + 1] = a[p.row][c]
    end
    eq({ line = p.lnum, icon = table.concat(cells) }, { line = p.lnum, icon = icon })
    for c = p.gap, first - 1 do
      allowed[p.row][c] = "gap"
    end
  end
  for r = 1, #b do
    for c = 1, #b[r] do
      local mode = allowed[r] and allowed[r][c]
      if mode == "gap" then
        if a[r][c] ~= " " and a[r][c] ~= b[r][c] then
          eq({ row = r, col = c, cell = a[r][c] }, { row = r, col = c, cell = b[r][c] })
        end
      elseif mode == nil and a[r][c] ~= b[r][c] then
        local function line(t)
          return table.concat(t[r])
        end
        eq({ row = r, col = c, screen = line(a) }, { row = r, col = c, screen = line(b) })
      end
    end
  end
end

local CASES = {
  { name = "wrap" },
  { name = "nowrap, текст шире окна", columns = 14, wo = { wrap = false } },
  { name = "узкое окно с переносом", columns = 12 },
  { name = "number и relativenumber", wo = { number = true, relativenumber = true } },
  { name = "list", wo = { list = true } },
  {
    name = "cursorline, курсор на символе выноски",
    wo = { cursorline = true },
    cursor = { 1, 2 },
  },
  { name = "conceallevel 0", wo = { conceallevel = 0 } },
  { name = "conceallevel 1", wo = { conceallevel = 1 } },
  { name = "conceallevel 2", wo = { conceallevel = 2, concealcursor = "nc" } },
  {
    name = "conceallevel 3, курсор на строке",
    wo = { conceallevel = 3 },
    cursor = { 3, 0 },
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
    local res = run(
      { name = "край", columns = 12 },
      icon,
      { "> > > > > - ! abc def" },
      { { 1, 11, 12 } }
    )
    local p = res.pos[1]
    eq({ gap = p.gap, sym_row = p.row }, { gap = 12, sym_row = 2 })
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
    if res.width == 1 then
      eq(a[2][1], icon)
    end
  end
end

-- Цвет: каждая ячейка текста выноски (с символа до конца строки; в строке продолжения — с текста
-- абзаца) — в цвете вида, многобайтные знаки целиком; маркер, префиксы, обычный пункт — прежние.
T["текст выноски в цвете вида до последней ячейки, кириллица целиком; обычный пункт и префиксы — нет"] = function()
  local lines = {
    "- ! купить молоко",
    "- купить молоко",
    "> - & в цитате",
    "  лениво дальше",
  }
  local res = run({ name = "цвет", columns = 40 }, "✓", lines, { { 1, 1, 2 }, { 3, 3, 4 } })
  local b, a = res.before.attr, res.after.attr
  local function span(r, from, to)
    local out = {}
    for c = from, to do
      out[#out + 1] = a[r][c]
    end
    return out
  end
  local function same(from, to, v)
    local out = {}
    for _ = from, to do
      out[#out + 1] = v
    end
    return out
  end
  -- строка 1: «- » прежние, «! купить молоко» (ячейки 3..17) — одним цветом, не прежним
  local colored = a[1][4]
  eq(colored ~= b[1][4], true)
  eq(span(1, 4, 17), same(4, 17, colored))
  eq(span(1, 1, 2), { b[1][1], b[1][2] })
  eq(span(1, 18, 40), vim.list_slice(b[1], 18, 40))
  -- строка 2 — обычный пункт: все ячейки прежние
  eq(a[2], b[2])
  -- строка 3 в цитате: «> - » прежние, «& в цитате» (5..14) — цветом вида
  eq(span(3, 1, 4), vim.list_slice(b[3], 1, 4))
  eq(span(3, 6, 14), same(6, 14, a[3][6]))
  eq(a[3][6] ~= b[3][6], true)
  -- строка 4, ленивое продолжение: два пробела прежние, «лениво дальше» (3..15) — цветом вида
  eq(span(4, 1, 2), vim.list_slice(b[4], 1, 2))
  eq(span(4, 3, 15), same(3, 15, a[4][3]))
  eq(span(4, 16, 40), vim.list_slice(b[4], 16, 40))
end

return T
