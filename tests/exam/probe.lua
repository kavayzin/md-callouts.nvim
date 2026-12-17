-- Средства экзамена, исполняемые в дочернем Neovim: раскраска буфера через публичный договор плагина.
--
-- Публичный договор, на котором стоит экзамен (#2, research):
--   К1. require("md_callouts").setup(opts) раскрашивает буферы с filetype из opts.filetypes
--       (по умолчанию { "markdown" }), уже открытые — сразу при setup, новые — к возврату из FileType.
--   К2. Метки — только в namespace "md_callouts" (nvim_get_namespaces().md_callouts).
--   К3. Выноска рисуется так: в строке маркера одна метка с virt_text_pos = "overlay", её virt_text
--       кончается иконкой вида с группой MdCallout<имя вида>; метка стоит на символе или на пробелах
--       перед ним (между меткой и символом — только пробелы и табы).
--   К4. Каждая строка текста пункта (абзаца, с которого пункт начинается) несёт метку с hl_group =
--       MdCallout<имя вида>. Других меток в namespace нет.
--   К5. После правки буфера раскраска сама сходится к раскраске документа с нуля.
--   К6. require("md_callouts").disable() убирает все свои метки и перестаёт следить; enable() возвращает.
-- Проекция ниже читает только это: внутреннее устройство плагина экзамену не видно.
local M = {}

M.NS = "md_callouts"

-- Виды экзамена: семь символов по умолчанию с именами и иконками шириной 1, чтобы проекция знала символ.
M.KINDS = {
  ["!"] = { name = "Bang", icon = "B" },
  ["?"] = { name = "Ask", icon = "A" },
  ["&"] = { name = "Amp", icon = "P" },
  ["~"] = { name = "Tilde", icon = "T" },
  ["@"] = { name = "At", icon = "R" },
  ["$"] = { name = "Dollar", icon = "D" },
  ["%"] = { name = "Percent", icon = "C" },
}
M.SYMBOLS = "!?&~@$%"

local function group_symbol()
  local by = {}
  for sym, k in pairs(M.KINDS) do
    by["MdCallout" .. k.name] = sym
  end
  return by
end

local function ns()
  return vim.api.nvim_get_namespaces()[M.NS]
end

-- Проекция меток буфера: отсортированный список строк
--   "I:<строка>:<байт символа>:<символ>"  — иконка (К3);
--   "C:<строка>:<символ>"                 — строка текста выноски в цвете вида (К4);
--   "X:<строка>:<что не так>"             — метка вне договора.
-- Строки с 0, как у меток Neovim.
function M.projection(buf, first, last)
  local id = ns()
  if not id then
    return { "X:-:нет namespace " .. M.NS }
  end
  local by = group_symbol()
  local out, seen = {}, {}
  local function add(s)
    if not seen[s] then
      seen[s] = true
      out[#out + 1] = s
    end
  end
  local from = first and { first, 0 } or 0
  local to = last and { last, -1 } or -1
  local marks = vim.api.nvim_buf_get_extmarks(buf, id, from, to, { details = true })
  for _, m in ipairs(marks) do
    local row, col, d = m[2], m[3], m[4]
    if d.virt_text then
      local chunk = d.virt_text[#d.virt_text]
      local group = type(chunk[2]) == "table" and chunk[2][#chunk[2]] or chunk[2]
      local sym = by[group]
      local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
      local at = line:find("[^ \t]", col + 1)
      if d.virt_text_pos ~= "overlay" then
        add(("X:%d:иконка не overlay (%s)"):format(row, tostring(d.virt_text_pos)))
      elseif not sym then
        add(("X:%d:иконка с чужой группой %s"):format(row, tostring(group)))
      elseif not at or line:sub(at, at + #sym - 1) ~= sym then
        add(
          ("X:%d:иконка не на символе (метка в байте %d)"):format(
            row,
            col
          )
        )
      elseif chunk[1]:sub(-#M.KINDS[sym].icon) ~= M.KINDS[sym].icon then
        add(
          ("X:%d:virt_text %q не кончается иконкой %q"):format(
            row,
            chunk[1],
            M.KINDS[sym].icon
          )
        )
      else
        add(("I:%d:%d:%s"):format(row, at - 1, sym))
      end
    elseif d.hl_group then
      local sym = by[d.hl_group]
      if not sym then
        add(("X:%d:цвет чужой группой %s"):format(row, tostring(d.hl_group)))
      else
        local stop = d.end_row or row
        if stop > row and (d.end_col or 0) == 0 then
          stop = stop - 1
        end
        for r = row, stop do
          add(("C:%d:%s"):format(r, sym))
        end
      end
    else
      add(("X:%d:метка без иконки и цвета"):format(row))
    end
  end
  table.sort(out)
  return out
end

-- Проекция ответа эталона ({row, col, sym, last}) в тех же строках.
function M.expected(callouts)
  local out = {}
  for _, c in ipairs(callouts) do
    out[#out + 1] = ("I:%d:%d:%s"):format(c.row, c.col, c.sym)
    for r = c.row, c.last do
      out[#out + 1] = ("C:%d:%s"):format(r, c.sym)
    end
  end
  table.sort(out)
  return out
end

-- Запись выноски фикстуры "row:col:sym:last" → {row, col, sym, last}.
function M.decode(list)
  local out = {}
  for _, s in ipairs(list or {}) do
    local row, col, sym, last = s:match("^(%d+):(%d+):(.-):(%d+)$")
    out[#out + 1] = { row = tonumber(row), col = tonumber(col), sym = sym, last = tonumber(last) }
  end
  return out
end

-- Новый буфер markdown со строками; раскраска готова к возврату из FileType (К1).
function M.open(lines)
  local buf = vim.api.nvim_create_buf(true, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = "markdown"
  return buf
end

-- Раскраска документа с нуля.
function M.render(lines)
  local buf = M.open(lines)
  local p = M.projection(buf)
  vim.api.nvim_buf_delete(buf, { force = true })
  return p
end

function M.same(a, b)
  return table.concat(a, "\n") == table.concat(b, "\n")
end

-- Разница двух проекций для сообщения: что лишнее, чего нет.
function M.diff(got, want)
  local g, w, out = {}, {}, {}
  for _, s in ipairs(got) do
    g[s] = true
  end
  for _, s in ipairs(want) do
    w[s] = true
  end
  for _, s in ipairs(want) do
    if not g[s] then
      out[#out + 1] = "нет    " .. s
    end
  end
  for _, s in ipairs(got) do
    if not w[s] then
      out[#out + 1] = "лишнее " .. s
    end
  end
  return table.concat(out, "\n")
end

-- Сверка пачки документов с ожиданием: { {id, lines, want = {callouts}} } → первые расхождения.
function M.check_docs(items, limit)
  local fails = {}
  for _, it in ipairs(items) do
    local got = M.render(it.lines)
    local want = M.expected(it.want)
    if not M.same(got, want) then
      fails[#fails + 1] = ("%s\n%s\n--- документ ---\n%s"):format(
        it.id,
        M.diff(got, want),
        table.concat(it.lines, "⏎\n")
      )
      if #fails >= (limit or 3) then
        break
      end
    end
  end
  return fails
end

-- Э3: цепочка случайных правок по зерну. После каждой правки раскраска буфера обязана сойтись
-- (К5, ждём до 500 мс) к раскраске того же текста с нуля; в конце цепочки — ещё раз после паузы.
-- Ответ: nil или текст первого расхождения с зерном, шагом и правкой.
local TOKENS = {
  "! ",
  "? ",
  "\\",
  "`",
  "```",
  "~~~",
  "> ",
  "- ",
  "1. ",
  "2) ",
  " ",
  "  ",
  "\t",
  "é",
  "🔥",
  "#",
  "*",
  "<div>",
  "!",
}

function M.edit_chain(seed, steps)
  local gen = require("exam.gen")
  local r = gen.rng(seed)
  local buf = M.open(gen.doc(seed))
  local api = vim.api
  local function lines()
    return api.nvim_buf_get_lines(buf, 0, -1, false)
  end
  local function row()
    return r.int(api.nvim_buf_line_count(buf)) - 1
  end
  -- байт начала случайного знака строки (или её конца)
  local function col(line)
    local starts = vim.str_utf_pos(line)
    starts[#starts + 1] = #line + 1
    return starts[r.int(#starts)] - 1
  end
  local function cmd(c)
    api.nvim_buf_call(buf, function()
      vim.cmd("silent! " .. c)
    end)
  end
  local ops = {
    function() -- вставка строки
      local at = r.int(api.nvim_buf_line_count(buf) + 1) - 1
      local l = gen.doc(seed * 7 + r.int(100000))[1] or ""
      api.nvim_buf_set_lines(buf, at, at, false, { l })
      return "вставка строки " .. at .. " " .. vim.inspect(l)
    end,
    function() -- удаление строк
      local at = row()
      local n = r.int(3)
      api.nvim_buf_set_lines(buf, at, math.min(at + n, api.nvim_buf_line_count(buf)), false, {})
      return ("удаление строк %d..+%d"):format(at, n)
    end,
    function() -- вставка знаков
      local at = row()
      local line = lines()[at + 1]
      local c, t = col(line), r.pick(TOKENS)
      api.nvim_buf_set_text(buf, at, c, at, c, { t })
      return ("вставка %s в %d:%d"):format(vim.inspect(t), at, c)
    end,
    function() -- удаление знаков
      local at = row()
      local line = lines()[at + 1]
      local starts = vim.str_utf_pos(line)
      if #starts == 0 then
        return "удаление знаков: пустая строка"
      end
      local i = r.int(#starts)
      local stop = starts[math.min(i + r.int(3), #starts + 1)] or (#line + 1)
      api.nvim_buf_set_text(buf, at, starts[i] - 1, at, stop - 1, {})
      return ("удаление знаков %d:%d..%d"):format(at, starts[i] - 1, stop - 1)
    end,
    function() -- разрыв строки
      local at = row()
      local c = col(lines()[at + 1])
      api.nvim_buf_set_text(buf, at, c, at, c, { "", "" })
      return ("разрыв строки %d:%d"):format(at, c)
    end,
    function() -- склейка строк
      local at = row()
      if at + 1 >= api.nvim_buf_line_count(buf) then
        return "склейка: последняя строка"
      end
      cmd(("%dj!"):format(at + 1))
      return "склейка строк " .. at
    end,
    function()
      cmd("undo")
      return "undo"
    end,
    function()
      cmd("redo")
      return "redo"
    end,
    function() -- открывающая ``` выше выносок
      local at = r.int(math.max(1, math.floor(api.nvim_buf_line_count(buf) / 2))) - 1
      local f = r.pick({ "```", "~~~", "````", "   ```" })
      api.nvim_buf_set_lines(buf, at, at, false, { f })
      return ("открывающая %s в строке %d"):format(f, at)
    end,
    function() -- удаление строки забора
      for i, l in ipairs(lines()) do
        if l:match("^%s*```") or l:match("^%s*~~~") then
          api.nvim_buf_set_lines(buf, i - 1, i, false, {})
          return "удаление забора в строке " .. (i - 1)
        end
      end
      return "удаление забора: заборов нет"
    end,
  }
  local function check(step, what, settle)
    local want = M.render(lines())
    local ok = vim.wait(500, function()
      return M.same(M.projection(buf), want)
    end, 1)
    if ok and settle then
      vim.wait(settle)
      ok = M.same(M.projection(buf), want)
    end
    if not ok then
      local got = M.projection(buf)
      local doc = table.concat(lines(), "⏎\n")
      api.nvim_buf_delete(buf, { force = true })
      return ("зерно %d, шаг %d (%s): метки не равны раскраске с нуля\n%s\n--- документ ---\n%s"):format(
        seed,
        step,
        what,
        M.diff(got, want),
        doc
      )
    end
  end
  local err = check(0, "открытие")
  if err then
    return err
  end
  local what
  for step = 1, steps do
    what = r.pick(ops)()
    err = check(step, what)
    if err then
      return err
    end
  end
  err = check(steps, "пауза после " .. what, 30)
  if err then
    return err
  end
  api.nvim_buf_delete(buf, { force = true })
end

return M
