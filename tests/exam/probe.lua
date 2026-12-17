-- Средства экзамена, исполняемые в дочернем Neovim: раскраска буфера через публичный договор плагина.
--
-- Публичный договор, на котором стоит экзамен (#2, research):
--   К1. require("md_callouts").setup(opts) раскрашивает буферы с filetype из opts.filetypes
--       (по умолчанию { "markdown" }): уже открытые — сразу, к возврату из setup; новые — к возврату
--       из FileType. Раскраска с нуля синхронна: её видно без ожидания.
--   К2. Метки — только в namespace "md_callouts" (nvim_get_namespaces().md_callouts) и постоянные
--       (nvim_buf_set_extmark, не ephemeral из decoration provider): их видят nvim_buf_get_extmarks,
--       соседи и :Inspect. Чужие namespace, их метки, опции окна и буфера (conceallevel, concealcursor)
--       и чужие группы подсветки плагин не трогает.
--   К3. Иконка: в строке маркера ровно одна метка с virt_text_pos = "overlay"; её virt_text — пробелы
--       и в конце иконка вида, у иконки группа MdCallout<имя вида>. Метка стоит на байте символа или
--       на пробеле или табе зазора перед ним. Других полей, кроме служебных (ICON_FIELDS), нет.
--   К4. Цвет: каждая строка текста пункта (абзаца, с которого пункт начинается; ленивые строки —
--       тоже, строка подчёркивания setext — нет) несёт ровно одну метку hl_group = MdCallout<имя>
--       в пределах этой строки, в байтах: от начала текста абзаца в строке (в строке маркера — байт
--       символа, дальше — первый непробельный байт после префиксов контейнеров) до конца строки
--       (end_row = строка и end_col = длина строки в байтах, или end_row = строка + 1 и end_col = 0).
--       Других полей, кроме служебных (COLOR_FIELDS), нет. Других меток в namespace нет.
--   К5. После любой правки буфера — через API (nvim_buf_set_lines, nvim_buf_set_text: TextChanged
--       при этом не приходит), ввод, undo и redo, :e!, замена всего буфера — метки не позже чем через
--       SETTLE_MS мс после возврата из правки равны раскраске того же текста с нуля и дальше не
--       меняются. Задержка одна: все тесты ждут ровно SETTLE_MS.
--   К6. require("md_callouts").disable() снимает все свои метки к возврату и перестаёт следить:
--       правки после него не раскрашиваются; enable() раскрашивает к возврату.
-- Стенд: буферы экзамена — nvim_create_buf(true, true) (buftype=nofile, без файла) или файл .md
-- (цепочки правок с :e!); правки идут через API (без TextChanged) и через ввод (nvim_input).
-- Проекция ниже читает только это: внутреннее устройство плагина экзамену не видно.
local M = {}

M.NS = "md_callouts"

-- К5: единственная задержка сходимости раскраски после правки, мс.
M.SETTLE_MS = 100

-- Служебные поля метки (nvim_buf_get_extmarks, details = true), которые договору безразличны;
-- значение false — поле допустимо только со значением false.
local COMMON =
  { ns_id = true, priority = true, right_gravity = true, invalidate = true, undo_restore = true }
M.ICON_FIELDS = vim.tbl_extend("force", COMMON, {
  virt_text = true,
  virt_text_pos = true,
  hl_mode = true,
  virt_text_hide = false,
  virt_text_repeat_linebreak = false,
})
M.COLOR_FIELDS = vim.tbl_extend("force", COMMON, {
  hl_group = true,
  end_row = true,
  end_col = true,
  end_right_gravity = true,
  hl_eol = false,
})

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

-- Поля метки вне договора: список "имя=значение".
local function extra_fields(d, allowed)
  local out = {}
  for k, v in pairs(d) do
    if allowed[k] == nil or (allowed[k] == false and v ~= false) then
      out[#out + 1] = k .. "=" .. vim.inspect(v, { newline = "", indent = "" })
    end
  end
  table.sort(out)
  return table.concat(out, " ")
end

-- Проекция меток буфера: отсортированный список строк, повторы сохраняются (дубль метки виден)
--   "I:<строка>:<байт символа>:<символ>"         — иконка (К3);
--   "C:<строка>:<с байта>:<до байта>:<символ>"   — отрезок строки в цвете вида (К4), до — не включая;
--   "X:<строка>:<что не так>"                    — метка вне договора.
-- Строки и байты с 0, как у меток Neovim.
function M.projection(buf, first, last)
  local id = ns()
  if not id then
    return { "X:-:нет namespace " .. M.NS }
  end
  local by = group_symbol()
  local out = {}
  local function add(s)
    out[#out + 1] = s
  end
  local from = first and { first, 0 } or 0
  local to = last and { last, -1 } or -1
  local marks = vim.api.nvim_buf_get_extmarks(buf, id, from, to, { details = true })
  for _, m in ipairs(marks) do
    local row, col, d = m[2], m[3], m[4]
    local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
    if d.virt_text then
      local text, groups = {}, {}
      for _, chunk in ipairs(d.virt_text) do
        text[#text + 1] = chunk[1]
        groups[#groups + 1] = type(chunk[2]) == "table" and chunk[2][#chunk[2]] or chunk[2]
      end
      local group = groups[#groups]
      local sym = by[group]
      local at = line:find("[^ \t]", col + 1)
      local extra = extra_fields(d, M.ICON_FIELDS)
      if d.virt_text_pos ~= "overlay" then
        add(("X:%d:иконка не overlay (%s)"):format(row, tostring(d.virt_text_pos)))
      elseif extra ~= "" then
        add(("X:%d:у иконки поля вне договора: %s"):format(row, extra))
      elseif not sym then
        add(("X:%d:иконка с чужой группой %s"):format(row, tostring(group)))
      elseif not at or line:sub(at, at + #sym - 1) ~= sym then
        add(
          ("X:%d:иконка не на символе (метка в байте %d)"):format(
            row,
            col
          )
        )
      elseif not table.concat(text):match("^ *" .. vim.pesc(M.KINDS[sym].icon) .. "$") then
        add(
          ("X:%d:virt_text %q — не пробелы и иконка %q"):format(
            row,
            table.concat(text),
            M.KINDS[sym].icon
          )
        )
      else
        add(("I:%d:%d:%s"):format(row, at - 1, sym))
      end
    elseif d.hl_group then
      local sym = by[d.hl_group]
      local extra = extra_fields(d, M.COLOR_FIELDS)
      local stop_row, stop_col = d.end_row or row, d.end_col or col
      if stop_row == row + 1 and stop_col == 0 then
        stop_row, stop_col = row, #line
      end
      if not sym then
        add(("X:%d:цвет чужой группой %s"):format(row, tostring(d.hl_group)))
      elseif extra ~= "" then
        add(("X:%d:у цвета поля вне договора: %s"):format(row, extra))
      elseif stop_row ~= row then
        add(
          ("X:%d:цвет на несколько строк (до %d:%d)"):format(
            row,
            stop_row,
            stop_col
          )
        )
      else
        add(("C:%d:%d:%d:%s"):format(row, col, stop_col, sym))
      end
    else
      add(
        ("X:%d:метка без иконки и цвета: %s"):format(
          row,
          extra_fields(d, COMMON)
        )
      )
    end
  end
  table.sort(out)
  return out
end

-- Проекция ответа эталона ({row, col, sym, last, from}) в тех же строках; lines — документ.
function M.expected(callouts, lines)
  local out = {}
  for _, c in ipairs(callouts) do
    out[#out + 1] = ("I:%d:%d:%s"):format(c.row, c.col, c.sym)
    for r = c.row, c.last do
      local start = r == c.row and c.col or c.from[r - c.row]
      out[#out + 1] = ("C:%d:%d:%d:%s"):format(r, start, #lines[r + 1], c.sym)
    end
  end
  table.sort(out)
  return out
end

-- Запись выноски фикстуры "row:col:sym:last[:from,from…]" → {row, col, sym, last, from}.
function M.decode(list)
  local out = {}
  for _, s in ipairs(list or {}) do
    local row, col, sym, last, rest = s:match("^(%d+):(%d+):(.-):(%d+):?([%d,]*)$")
    local from = {}
    for n in rest:gmatch("%d+") do
      from[#from + 1] = tonumber(n)
    end
    out[#out + 1] =
      { row = tonumber(row), col = tonumber(col), sym = sym, last = tonumber(last), from = from }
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

-- Разница двух проекций для сообщения: чего нет, что лишнее (с повторами: дубль метки — лишнее).
function M.diff(got, want)
  local count, out = {}, {}
  for _, s in ipairs(got) do
    count[s] = (count[s] or 0) + 1
  end
  for _, s in ipairs(want) do
    count[s] = (count[s] or 0) - 1
  end
  local keys = vim.tbl_keys(count)
  table.sort(keys)
  for _, s in ipairs(keys) do
    for _ = 1, -count[s] do
      out[#out + 1] = "нет    " .. s
    end
    for _ = 1, count[s] do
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
    local want = M.expected(it.want, it.lines)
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

-- Э3: цепочка случайных правок по зерну в буфере файла .md (нужен для :e!). Каждая правка — свой блок
-- отмены (как у пользователя: undo снимает одну правку, а не всю цепочку с исходным документом).
-- После каждой правки метки обязаны сойтись к раскраске того же текста с нуля за SETTLE_MS (К5),
-- в конце цепочки — и остаться такими ещё SETTLE_MS.
-- Ответ: nil или текст первого расхождения с зерном, шагом и правкой.
local TOKENS = {
  "! ",
  "? ",
  "& ",
  "% ",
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
local FENCES = { "```", "~~~", "````", "   ```", "```lua", "~~~~~~" }

function M.edit_chain(seed, steps)
  local gen = require("exam.gen")
  local r = gen.rng(seed)
  local api = vim.api
  local path = vim.fn.tempname() .. ".md"
  vim.fn.writefile(gen.doc(seed), path)
  vim.cmd("silent edit " .. vim.fn.fnameescape(path))
  local buf = api.nvim_get_current_buf()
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
  local function some_lines()
    local out = gen.doc(seed * 7 + r.int(100000))
    return vim.list_slice(out, 1, math.min(#out, r.int(4)))
  end
  local ops = {
    function() -- вставка строки
      local at = r.int(api.nvim_buf_line_count(buf) + 1) - 1
      local l = gen.doc(seed * 7 + r.int(100000))[1] or ""
      api.nvim_buf_set_lines(buf, at, at, false, { l })
      return "вставка строки " .. at .. " " .. vim.inspect(l)
    end,
    function() -- вставка нескольких строк одной правкой
      local at = r.int(api.nvim_buf_line_count(buf) + 1) - 1
      local ls = some_lines()
      api.nvim_buf_set_lines(buf, at, at, false, ls)
      return "вставка строк в " .. at .. " " .. vim.inspect(ls)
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
    function() -- вставка текста в несколько строк внутрь строки
      local at = row()
      local c = col(lines()[at + 1])
      local t = { r.pick(TOKENS), r.pick(TOKENS) .. "x", r.pick(TOKENS) }
      api.nvim_buf_set_text(buf, at, c, at, c, t)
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
    function() -- открывающая или закрывающая строка забора в любом месте
      local at = r.int(api.nvim_buf_line_count(buf) + 1) - 1
      local f = r.pick(FENCES)
      api.nvim_buf_set_lines(buf, at, at, false, { f })
      return ("забор %s в строке %d"):format(f, at)
    end,
    function() -- удаление случайной строки забора
      local found = {}
      for i, l in ipairs(lines()) do
        if l:match("^%s*```") or l:match("^%s*~~~") then
          found[#found + 1] = i - 1
        end
      end
      if #found == 0 then
        return "удаление забора: заборов нет"
      end
      local at = r.pick(found)
      api.nvim_buf_set_lines(buf, at, at + 1, false, {})
      return "удаление забора в строке " .. at
    end,
    function() -- замена всего буфера (форматтер)
      local ls = gen.doc(seed * 13 + r.int(100000))
      api.nvim_buf_set_lines(buf, 0, -1, false, ls)
      return "замена всего буфера"
    end,
    function() -- файл изменился на диске, :e! перечитывает как правку (undoreload: можно отменить)
      vim.fn.writefile(gen.doc(seed * 17 + r.int(100000)), path)
      cmd("edit!")
      return ":e! (файл переписан)"
    end,
    function() -- :e! без истории отмены (undoreload=0, как у файла больше undoreload строк):
      -- буфер перечитывается целиком, nvim_buf_attach шлёт on_reload, а не on_lines
      vim.fn.writefile(gen.doc(seed * 19 + r.int(100000)), path)
      local keep = vim.o.undoreload
      vim.o.undoreload = 0
      cmd("edit!")
      vim.o.undoreload = keep
      return ":e! без отмены (файл переписан)"
    end,
  }
  local function done()
    vim.cmd("silent! bwipeout! " .. buf)
    os.remove(path)
  end
  local function check(step, what, hold)
    local want = M.render(lines())
    local ok = vim.wait(M.SETTLE_MS, function()
      return M.same(M.projection(buf), want)
    end, 1)
    if ok and hold then
      vim.wait(M.SETTLE_MS)
      ok = M.same(M.projection(buf), want)
    end
    if not ok then
      local got = M.projection(buf)
      local doc = table.concat(lines(), "⏎\n")
      done()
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
    -- конец блока отмены: следующая правка — отдельный шаг undo
    api.nvim_buf_call(buf, function()
      vim.o.undolevels = vim.o.undolevels
    end)
    err = check(step, what)
    if err then
      return err
    end
  end
  err = check(steps, "пауза после " .. what, true)
  if err then
    return err
  end
  done()
end

return M
