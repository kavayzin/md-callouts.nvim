-- Э4 и критерий 3. Экран дочернего Neovim по ячейкам: иконка шириной 1 и 2 на месте символа
-- не сдвигает текст и не съедает пробел до текста. Ячейки до setup и после сравниваются целиком:
--   - иконка занимает ровно ячейки, кончающиеся ячейкой символа;
--   - левее иконки в зазоре между маркером и символом — прежние ячейки или пробелы;
--   - все прочие ячейки экрана (маркер, пробел после символа, текст, номера, другие строки) — прежние.
-- Иконка шире зазора на границе переноса строки — открытый вопрос research, здесь не проверяется.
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

local function run(case, icon)
  child.boot(10, case.columns or 30)
  child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
  child.bo.filetype = "markdown"
  return child.lua(GRAB .. [[
    local case, icon, callouts = ...
    for k, v in pairs(case.wo or {}) do vim.wo[k] = v end
    for k, v in pairs(case.o or {}) do vim.o[k] = v end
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
  ]], { case, icon, CALLOUTS })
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

T["текст выноски в цвете вида, обычный пункт — нет"] = function()
  local res = run({ name = "цвет" }, "✓")
  local b, a = res.before.attr, res.after.attr
  -- «abc» в строке 1 (выноска) и в строке 2 (обычный пункт): до setup одинаковы, после — разные
  eq(b[1][5] == b[2][3], true)
  eq(a[1][5] ~= a[2][3], true)
end

return T
