-- Адаптер порта окна над Neovim. Каркас #2.

local M = {}
local H = {}

---Буква режима для `concealcursor`: n, v, i или c.
---@return string
---@hsl command
function H.mode_letter()
  local mode = vim.fn.mode():sub(1, 1)
  if mode == "v" or mode == "V" or mode == "\22" then
    return "v"
  elseif mode == "i" or mode == "R" then
    return "i"
  end
  return mode == "c" and "c" or "n"
end

---Лежит ли строка в выделении (Visual и Select): Neovim снимает скрытие с его строк во всех окнах буфера.
---@param win integer
---@param row integer
---@return boolean
---@hsl command
function H.selected(win, row)
  if
    vim.api.nvim_win_get_buf(win) ~= vim.api.nvim_get_current_buf()
    or not vim.fn.mode():find("^[vV\22sS\19]")
  then
    return false
  end
  local from, to = vim.fn.line("v"), vim.fn.line(".")
  return math.min(from, to) <= row + 1 and row + 1 <= math.max(from, to)
end

---Скрывает ли окно знаки строки: `conceallevel` не 0; строка выделения скрыта, только если в `concealcursor` есть
---`v`, строка курсора текущего окна — только если в нём есть буква режима (в остальных окнах курсор скрытие не
---снимает).
---@param win integer
---@param row integer
---@return boolean
---@hsl command
function H.conceals(win, row)
  if vim.wo[win].conceallevel == 0 then
    return false
  end
  local concealcursor = vim.wo[win].concealcursor
  if not concealcursor:find("v", 1, true) and H.selected(win, row) then
    return false
  end
  if win ~= vim.api.nvim_get_current_win() or vim.api.nvim_win_get_cursor(win)[1] - 1 ~= row then
    return true
  end
  return concealcursor:find(H.mode_letter(), 1, true) ~= nil
end

---Скрытые байты строки: байт с 0 → `cchar` скрытия ("" — без него). Чужие метки с `conceal` и захваты
---tree-sitter `highlights` с `conceal`, пока буфер подсвечен tree-sitter.
---@param buf integer
---@param row integer
---@param line string
---@return table<integer, string>
---@hsl command
function H.hidden(buf, row, line)
  local out = {}
  local marks = vim.api.nvim_buf_get_extmarks(
    buf,
    -1,
    { row, 0 },
    { row, -1 },
    { details = true, overlap = true }
  )
  for _, mark in ipairs(marks) do
    local details = mark[4]
    if details.conceal ~= nil then
      local first = mark[2] < row and 0 or mark[3]
      local stop = (details.end_row or mark[2]) > row and #line or (details.end_col or mark[3])
      for byte = first, stop - 1 do
        out[byte] = out[byte] or details.conceal
      end
    end
  end
  local parser = vim.treesitter.highlighter.active[buf]
    and vim.treesitter.get_parser(buf, nil, { error = false })
  if parser then
    parser:for_each_tree(function(tree, language_tree)
      local query = vim.treesitter.query.get(language_tree:lang(), "highlights")
      if not query then
        return
      end
      for id, node, metadata in query:iter_captures(tree:root(), buf, row, row + 1) do
        local conceal = (metadata[id] or {}).conceal or metadata.conceal
        if conceal ~= nil then
          local range = vim.treesitter.get_range(node, buf, metadata[id])
          local first = range[1] < row and 0 or range[2]
          local stop = range[4] > row and #line or range[5]
          for byte = first, stop - 1 do
            out[byte] = out[byte] or conceal
          end
        end
      end
    end)
  end
  return out
end

---Длина знака UTF-8 по первому байту.
---@param byte integer
---@return integer
---@hsl pure
function H.char_len(byte)
  if byte >= 0xF0 then
    return 4
  elseif byte >= 0xE0 then
    return 3
  elseif byte >= 0xC0 then
    return 2
  end
  return 1
end

---Ширина знака в ячейках от столбца `vcol` окна (таб — до ближайшей позиции табуляции).
---@param win integer
---@param char string
---@param vcol integer
---@return integer
---@hsl command
function H.char_cells(win, char, vcol)
  if char == "\t" then
    return (
      vim.api.nvim_win_call(win, function()
        return vim.fn.strdisplaywidth(char, vcol)
      end)
    )
  end
  return vim.fn.strdisplaywidth(char)
end

---Ширина байтов `col`..`end_col` строки: серия подряд скрытых знаков одна клетка по правилу порта окна (П-9).
---@param win integer
---@param line string
---@param hidden table<integer, string>
---@param col integer
---@param end_col integer
---@return integer
---@hsl command
function H.width(win, line, hidden, col, end_col)
  local level = vim.wo[win].conceallevel
  local byte, vcol, total, in_series = 0, 0, 0, false
  while byte < end_col and byte < #line do
    local size = H.char_len(line:byte(byte + 1))
    local cells
    if hidden[byte] == nil then
      in_series = false
      cells = H.char_cells(win, line:sub(byte + 1, byte + size), vcol)
    elseif in_series then
      cells = 0
    else
      in_series = true
      cells = (level == 1 or (level == 2 and hidden[byte] ~= "")) and 1 or 0
    end
    if byte >= col then
      total = total + cells
    end
    vcol = vcol + cells
    byte = byte + size
  end
  return total
end

---Адаптер: ширина байтов в окне с учётом настоящего скрытия — захваты tree-sitter с `conceal`
---(`get_parser`, `query.get`, `iter_captures`, `get_range`: есть в 0.12.7 и в 0.13.0), чужие метки с `conceal`,
---`conceallevel` и `concealcursor` именно этого окна, строка курсора этого окна, выделение, `virtcol` для табов. Правило скрытия — как в порте окна (П-9: уровень 1 — серия скрытых
---байтов одна клетка, уровень 2 — клетка только у скрытия с `cchar`); результат `nvim_win_call` — первое значение
---в скобках (0.12.7 и 0.13.0 различаются числом значений).
---`get_captures_at_pos` не берём (устарела в 0.13).
---@return md_callouts.ViewPort
---@hsl command
function M.new()
  return {
    cells = function(win, row, col, end_col)
      local buf = vim.api.nvim_win_get_buf(win)
      local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
      return H.width(
        win,
        line,
        H.conceals(win, row) and H.hidden(buf, row, line) or {},
        col,
        end_col
      )
    end,
    hides = function(win, row)
      return vim.wo[win].conceallevel >= 2 and H.conceals(win, row)
    end,
    icon_cells = function(icon)
      return vim.fn.strdisplaywidth(icon)
    end,
    focus = function(win)
      local current = win == vim.api.nvim_get_current_win()
      return vim.api.nvim_win_get_cursor(win)[1] - 1, current and vim.fn.mode() or nil
    end,
  }
end

return M
