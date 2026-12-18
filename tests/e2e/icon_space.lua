-- Общие средства тестов пробела после иконки (#5): дочерний Neovim, настройка и замер клеток экрана.
-- Замер не читает метки: он смотрит на ячейки окна, поэтому не зависит от того, как плагин рисует.
--
-- Клетки между иконкой и текстом считаются так: знак начала текста ищется по screenpos (curscol —
-- клетка самого знака, а не виртуального текста перед ним), влево от него считаются пустые клетки,
-- первая непустая — иконка (правая половина широкой иконки читается screenstring как ""). Остаток записи
-- символа (ячейки после первой) при conceallevel 0 и 1 закрыт пробелами — он в счёт не идёт, при 2 и 3 его на
-- экране нет (решение владельца 18.12.2026).
local M = {}

-- Настройка «пробел после иконки»: имя ключа setup — одно место; его назначит plan.
M.OPTION = "icon_space"

-- Число клеток между иконкой и текстом: инвариант #2 и закон #5.
function M.gap(on)
  return on and 2 or 1
end

-- Код, который ставится в дочерний Neovim один раз: _G.icon_space.
M.CHILD = [[
  local S = {}
  local function cell(row, c)
    return vim.fn.screenstring(row, c)
  end
  function S.row_text(row)
    local t = {}
    for c = 1, vim.o.columns do
      t[#t + 1] = cell(row, c)
    end
    return table.concat(t)
  end
  -- Первый знак текста, который начинается с байта t (с 0) строки lnum (с 1).
  local function first_char(lnum, t)
    local line = vim.fn.getline(lnum)
    return vim.fn.strcharpart(line:sub(t + 1), 0, 1)
  end
  -- Клетка начала текста по тому, что на экране: ближайшая к подсказке screenpos клетка, с которой строка
  -- экрана читается как начало текста (до 6 знаков). screenpos только подсказывает: рядом со скрытыми знаками
  -- Neovim 0.12.7 с inline-метками считает скрытый знак за клетку, а на экране его нет.
  function S.text_cell(row, hint, lnum, t)
    local want = vim.fn.strcharpart(vim.fn.getline(lnum):sub(t + 1), 0, 6)
    local best
    for c = 1, vim.o.columns do
      local c2, ok = c, true
      for i = 0, vim.fn.strchars(want) - 1 do
        local w = vim.fn.strcharpart(want, i, 1)
        if c2 > vim.o.columns then
          break
        end
        if cell(row, c2) ~= w then
          ok = false
          break
        end
        c2 = c2 + math.max(1, vim.fn.strdisplaywidth(w))
      end
      if ok and (not best or math.abs(c - hint) < math.abs(best - hint)) then
        best = c
      end
    end
    return best or hint
  end
  -- Ячейки остатка записи символа, стоящей перед текстом с байта t: при conceallevel 0 и 1 — все после первой
  -- (скрытая косая при 1 — тоже ячейка), при 2 и 3 остаток скрыт.
  function S.rest(lnum, t)
    local record = vim.fn.getline(lnum):sub(1, t):match("(%S+)%s+$")
    return vim.wo.conceallevel >= 2 and 0 or vim.fn.strdisplaywidth(record) - 1
  end
  -- Замер строки: клетки между иконкой и текстом сверх остатка записи, что стоит в клетке иконки, где текст и где
  -- иконка кончается.
  function S.measure(lnum, t)
    local p = vim.fn.screenpos(0, lnum, t + 1)
    local row = p.row
    if row == 0 then
      return { err = "текст строки " .. lnum .. " не на экране" }
    end
    local ch = first_char(lnum, t)
    local tc = S.text_cell(row, p.curscol, lnum, t)
    if cell(row, tc) ~= ch then
      return {
        err = ("в клетке начала текста %q, а не %q"):format(cell(row, tc), ch),
        screen = S.row_text(row),
      }
    end
    local n, c = 0, tc - 1
    while c >= 1 and cell(row, c) == " " do
      n, c = n + 1, c - 1
    end
    local icon, icon_end = cell(row, c), c
    if icon == "" and c > 1 then
      icon = cell(row, c - 1)
    end
    return {
      gap = n - S.rest(lnum, t),
      icon = icon,
      icon_end = icon_end,
      row = row,
      col = tc,
      screen = S.row_text(row),
    }
  end
  -- Ждёт до 500 мс (договор К5 #2), пока замер всех строк не станет таким, как надо.
  function S.settle(rows, want_gap)
    local res
    vim.wait(500, function()
      vim.cmd("redraw!")
      res = {}
      local ok = true
      for i, r in ipairs(rows) do
        res[i] = S.measure(r.lnum, r.t)
        ok = ok and res[i].gap == want_gap and res[i].icon == r.icon
      end
      return ok
    end, 5)
    return res
  end
  -- Ячейки окна целиком: текст и атрибуты.
  function S.grid()
    vim.cmd("redraw!")
    local out = {}
    local top = vim.fn.win_screenpos(0)[1]
    for r = top, top + vim.api.nvim_win_get_height(0) - 1 do
      local a = {}
      for c = 1, vim.o.columns do
        a[c] = vim.fn.screenattr(r, c)
      end
      out[#out + 1] = S.row_text(r) .. " " .. table.concat(a, ",")
    end
    return out
  end
  function S.ours()
    local id = vim.api.nvim_get_namespaces().md_callouts
    return id and #vim.api.nvim_buf_get_extmarks(0, id, 0, -1, {}) or 0
  end
  -- Без tree-sitter и syntax буфера: атрибуты экрана — только от плагина (инкрементальный разбор
  -- tree-sitter правленого буфера и разбор с нуля красят чужие знаки по-разному).
  function S.plain(buf)
    pcall(vim.treesitter.stop, buf)
    vim.bo[buf].syntax = "OFF"
  end
  -- Раскраска того же текста с нуля в том же окне и с тем же видом окна: ячейки и число своих меток.
  function S.fresh()
    local win, old = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
    local view = vim.fn.winsaveview()
    local buf = vim.api.nvim_create_buf(true, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.api.nvim_buf_get_lines(old, 0, -1, false))
    vim.api.nvim_win_set_buf(win, buf)
    vim.bo[buf].filetype = "markdown"
    if S.plain_buffers then
      S.plain(buf)
    end
    vim.fn.winrestview(view)
    vim.cmd("redraw!")
    local g, n = S.grid(), S.ours()
    vim.api.nvim_win_set_buf(win, old)
    vim.fn.winrestview(view)
    vim.api.nvim_buf_delete(buf, { force = true })
    return { grid = g, marks = n }
  end
  -- Правка сошлась к раскраске с нуля (ждём до 500 мс): nil или первое расхождение.
  function S.converged()
    local want = S.fresh()
    local got
    local ok = vim.wait(500, function()
      got = { grid = S.grid(), marks = S.ours() }
      return vim.deep_equal(got, want)
    end, 5)
    if ok then
      return nil
    end
    if got.marks ~= want.marks then
      return ("своих меток %d, с нуля %d"):format(got.marks, want.marks)
    end
    for r = 1, #want.grid do
      if got.grid[r] ~= want.grid[r] then
        return ("строка экрана %d\nесть:   %s\nс нуля: %s"):format(r, got.grid[r], want.grid[r])
      end
    end
  end
  _G.icon_space = S
]]

-- Дочерний Neovim со средствами замера.
function M.child()
  local child = require("exam.child").new()
  local boot = child.boot
  function child.boot(lines, columns)
    boot(lines, columns)
    child.lua(M.CHILD)
  end
  -- setup плагина: виды { [символ] = { name, icon } } и настройка пробела.
  function child.setup_space(kinds, on)
    child.lua(
      [[
      local kinds, key, on = ...
      require("md_callouts").setup({ kinds = kinds, [key] = on })
    ]],
      { kinds, M.OPTION, on }
    )
  end
  -- Открыть строки файлом .md в текущем окне (:edit — как пользователь; соседям нужен BufWinEnter).
  function child.edit(lines)
    child.lua(
      [[
      local path = vim.fn.tempname() .. ".md"
      vim.fn.writefile(..., path)
      vim.cmd("edit " .. vim.fn.fnameescape(path))
    ]],
      { lines }
    )
  end
  function child.measure(lnum, t)
    return child.lua("return icon_space.measure(...)", { lnum, t })
  end
  return child
end

-- Строка выноски документа: номер строки (с 1) и байт начала текста (с 0) — по символу в строке.
-- word — символ, как он записан в строке (с косой, если экранирован).
function M.locate(lines, word)
  for i, l in ipairs(lines) do
    local s, e = l:find(" " .. word .. " ", 1, true)
    if s then
      return { lnum = i, t = e }
    end
  end
  error("в документе нет символа " .. word)
end

-- Понятное сообщение замера для eq: то, что сравнивается, и экранная строка.
function M.report(what, m, icon, want_gap)
  return {
    what = what,
    gap = m.gap,
    icon = m.icon,
    err = m.err,
    screen = (m.gap == want_gap and m.icon == icon and not m.err) and "" or m.screen,
  }
end

function M.expected(what, icon, want_gap)
  return { what = what, gap = want_gap, icon = icon, screen = "" }
end

return M
