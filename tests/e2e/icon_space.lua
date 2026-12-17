-- Общие средства тестов пробела после иконки (#5): дочерний Neovim, настройка и замер клеток экрана.
-- Замер не читает метки: он смотрит на ячейки окна (иконку ядро рисует по окну, ephemeral overlay —
-- договор К3 tests/exam/probe.lua), поэтому не зависит от того, как плагин рисует.
-- Число клеток «одна без настройки» держит ядро (test_screen, test_stand); здесь — только то, что
-- добавляет #5: с настройкой клеток на одну больше, чем пробелов в буфере, и текст сдвинут ровно на
-- одну клетку против экрана того же окна до setup (решения владельца 7811327940, п. 1, 2, 5).
--
-- Клетки между иконкой и текстом считаются так: знак начала текста ищется по screenpos (curscol —
-- клетка самого знака, а не виртуального текста перед ним), влево от него считаются пустые клетки,
-- первая непустая — иконка (правая половина широкой иконки читается screenstring как "").
local M = {}

-- Настройка «пробел после иконки»: имя ключа setup — одно место; его назначит plan.
M.OPTION = "icon_space"

-- Клеток между иконкой и текстом с настройкой: пробелов в буфере после записи символа плюс одна
-- (решение владельца 7811327940, п. 2).
function M.gap(spaces)
  return spaces + 1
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
  -- Замер строки: клетки между иконкой и текстом, что стоит в клетке иконки, где текст.
  function S.measure(lnum, t)
    local p = vim.fn.screenpos(0, lnum, t + 1)
    local row, tc = p.row, p.curscol
    if row == 0 then
      return { err = "текст строки " .. lnum .. " не на экране" }
    end
    local ch = first_char(lnum, t)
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
    local icon = cell(row, c)
    if icon == "" and c > 1 then
      icon = cell(row, c - 1)
    end
    return { gap = n, icon = icon, row = row, col = tc, screen = S.row_text(row) }
  end
  -- Ждёт до 500 мс (договор К5 #2), пока замер всех строк не станет таким, как надо.
  -- У строки свой want_gap (r.gap) или общий.
  function S.settle(rows, want_gap)
    local res
    vim.wait(500, function()
      vim.cmd("redraw!")
      res = {}
      local ok = true
      for i, r in ipairs(rows) do
        res[i] = S.measure(r.lnum, r.t)
        ok = ok and res[i].gap == (r.gap or want_gap) and res[i].icon == r.icon
      end
      return ok
    end, 5)
    return res
  end
  -- Клетка начала текста каждой строки до setup (экран того же окна без плагина).
  function S.control(rows)
    vim.cmd("redraw!")
    local out = {}
    for i, r in ipairs(rows) do
      local p = vim.fn.screenpos(0, r.lnum, r.t + 1)
      out[i] = { row = p.row, col = p.curscol }
    end
    return out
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
  function child.control(rows)
    return child.lua("return icon_space.control(...)", { rows })
  end
  return child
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
