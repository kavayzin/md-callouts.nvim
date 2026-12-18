-- Средства экзамена, исполняемые в дочернем Neovim: раскраска буфера через публичный договор плагина.
--
-- Модель символа (решение владельца 7809742004, словарь #1): символ — слово сразу после маркера
-- пункта и зазора, до пробела, таба или конца строки, целиком (`!`, `!!`, `->`); обратная косая перед
-- знаком пунктуации ASCII — запись этого знака (`\+` — символ `+`). Пункт — выноска, если его первый
-- абзац начат в строке маркера и его первое слово — символ одного из видов настройки.
--
-- Публичный договор, на котором стоит экзамен (#2, research):
--   К1. require("md_callouts").setup(opts) раскрашивает буферы с filetype из opts.filetypes
--       (по умолчанию { "markdown" }): уже открытые — сразу, к возврату из setup; новые — к возврату
--       из FileType. Раскраска с нуля синхронна: её видно без ожидания. Повторный setup, повторный
--       FileType того же буфера и setup заново созданного модуля (:Lazy reload) не добавляют ни
--       автокоманд, ни подписок (on_lines и on_bytes), ни меток, ни работы на правку (в буфере с окном
--       и без окна), ни рисования по окну на кадр (ephemeral-метки на один redraw!).
--   К2. Постоянные метки — только в namespace "md_callouts" (nvim_get_namespaces().md_callouts),
--       через nvim_buf_set_extmark: их видят nvim_buf_get_extmarks, соседи и :Inspect. Чужие namespace
--       (и безымянные), их метки, опции окна и буфера, чужие группы подсветки, matchadd и syntax
--       плагин не трогает. Ошибок и предупреждений плагин не порождает — ни сразу, ни в таймерах:
--       ни строк ошибок в :messages, ни nvim_echo с err = true или группой ErrorMsg/WarningMsg (так
--       пишут vim.notify ERROR и WARN), ни nvim_err_write, ни v:errmsg (ошибка под silent! и pcall).
--       Исключения — ошибки рантайма Neovim, не плагина: список RUNTIME_NOISE, у каждой причина.
--   К3. Символ: в строке маркера ровно одна постоянная метка-якорь без отображения — от первого байта
--       записи символа до байта после неё (end_row = строка, end_col), других полей, кроме служебных
--       (SYMBOL_FIELDS), нет. Иконку вида плагин рисует в каждом окне сам (рисование по окну): иконка
--       кончается в первой видимой ячейке записи символа — столбец иконок от символа не зависит (решение
--       владельца 18.12.2026); ячейки от зазора после маркера до иконки — только пробелы. Остаток записи
--       (видимые ячейки после первой): при conceallevel 2 и 3, когда скрытие в строке действует, скрыт, и
--       за иконкой сразу прежний разделитель перед текстом (пробел или таб любой ширины); иначе — пробелы,
--       текст на месте. Ни одного видимого знака записи не остаётся (`- ✓-> three` — неверно). Скрытые
--       окном знаки записи ячеек не занимают. Раскладка — по каждому окну: его conceallevel, concealcursor,
--       строка курсора (только у текущего окна), выделение, ширина, табы. Иконка — в группе своего вида
--       (MdCallout<имя>): ячейка иконки равна ячейке виртуального текста с одной этой группой.
--       Постоянных меток с virt_text у плагина нет. Экран сверяют tests/e2e/test_screen.lua,
--       test_stand.lua, test_live.lua и test_edits.lua (экран раскраски с нуля в другом процессе).
--   К4. Цвет: каждая строка текста пункта (абзаца, с которого пункт начинается; ленивые строки —
--       тоже, строка подчёркивания setext — нет) несёт ровно одну метку hl_group = MdCallout<имя>
--       в пределах этой строки, в байтах: в строке маркера — от первого байта маркера (`-`, `*`, `+`,
--       первая цифра номера) до конца строки; дальше — от первого непробельного байта после префиксов
--       контейнеров до конца строки (end_row = строка и end_col = длина строки в байтах, или
--       end_row = строка + 1 и end_col = 0). Отступ и `>` не красятся (решение владельца 7811327349).
--       Приоритет метки цвета ниже подсветки tree-sitter (100): встроенная разметка текста (код, жирный,
--       ссылка) сохраняет свои цвета, цвет вида ложится под них. Отрезок от маркера до конца записи
--       символа — в цвете вида поверх tree-sitter (решение владельца 18.12.2026), во всех режимах и на
--       строке курсора: его рисует окно (ephemeral), в метках его нет. Других полей, кроме служебных
--       (COLOR_FIELDS), нет. Других меток в namespace нет.
--   К5. После любой правки буфера — через API (nvim_buf_set_lines, nvim_buf_set_text: TextChanged
--       при этом не приходит), несколько правок за один такт (форматтер, :g, LSP), ввод, undo и redo,
--       :e!, замена всего буфера, в том числе в буфере, который не текущий, — метки не позже чем
--       через SETTLE_MS мс после возврата из правки равны раскраске того же текста с нуля, посчитанной
--       другим процессом Neovim, и дальше не меняются: у плагина не остаётся взведённых таймеров
--       (активных таймеров libuv и таймеров timer_start не больше, чем до setup). Экран окна правленого
--       буфера тогда же равен экрану того же текста, раскрашенного с нуля другим процессом в окне того
--       же размера, вида и опций. Правки в буфере без окна — тоже: метки сходятся, а когда буфер снова
--       в окне, экран верен. Задержка одна: все тесты ждут SETTLE_MS.
--   К6. require("md_callouts").disable() снимает все свои метки к возврату и перестаёт следить:
--       правки и новые буферы после него не раскрашиваются, отложенная перерисовка не доходит; на экране
--       нет ни одной нашей ячейки (иконки и цвета вида) — ни в одном окне;
--       enable() раскрашивает к возврату и снова следит за правками и новыми буферами.
-- Стенд: буферы экзамена — nvim_create_buf(true, true) (buftype=nofile, без файла) или файл .md
-- (цепочки правок с :e!); правки идут через API (без TextChanged) и через ввод (nvim_input).
-- Проекция ниже читает только это: внутреннее устройство плагина экзамену не видно.
local M = {}

M.NS = "md_callouts"

-- К5: единственная задержка сходимости раскраски после правки, мс (решение владельца 7811327349).
M.SETTLE_MS = 100

-- Служебные поля метки (nvim_buf_get_extmarks, details = true), которые договору безразличны;
-- значение false — поле допустимо только со значением false.
local COMMON =
  { ns_id = true, priority = true, right_gravity = true, invalidate = true, undo_restore = true }
M.SYMBOL_FIELDS = vim.tbl_extend("force", COMMON, {
  end_row = true,
  end_col = true,
  end_right_gravity = true,
  hl_eol = false,
})
M.COLOR_FIELDS = vim.tbl_extend("force", M.SYMBOL_FIELDS, { hl_group = true })

-- Виды экзамена: семь по умолчанию, одиннадцать друга (7809631788) и символы, которые без косой
-- читаются разметкой, составные, из трёх знаков, буква и сама косая. Иконки — ASCII шириной 1.
M.KINDS = {
  ["!"] = { name = "Bang", icon = "B" },
  ["?"] = { name = "Ask", icon = "A" },
  ["&"] = { name = "Amp", icon = "P" },
  ["~"] = { name = "Tilde", icon = "T" },
  ["@"] = { name = "At", icon = "R" },
  ["$"] = { name = "Dollar", icon = "D" },
  ["%"] = { name = "Percent", icon = "C" },
  ["!!"] = { name = "BangBang", icon = "W" },
  ["->"] = { name = "Arrow", icon = "N" },
  ["+"] = { name = "Plus", icon = "S" },
  ["-"] = { name = "Minus", icon = "M" },
  ["^"] = { name = "Caret", icon = "U" },
  ["#"] = { name = "Hash", icon = "H" },
  [">"] = { name = "Gt", icon = "G" },
  ["*"] = { name = "Star", icon = "X" },
  ["=>"] = { name = "Fat", icon = "F" },
  ["?!"] = { name = "Interrobang", icon = "I" },
  ["<->"] = { name = "Both", icon = "O" },
  ["1."] = { name = "One", icon = "1" },
  ["b"] = { name = "Bee", icon = "E" },
  ["\\"] = { name = "Backslash", icon = "K" },
}

-- Символы видов экзамена списком (вход эталона), в постоянном порядке.
function M.symbols()
  local out = vim.tbl_keys(M.KINDS)
  table.sort(out)
  return out
end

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
--   "S:<строка>:<с байта>:<до байта>"            — якорь символа (К3), до — не включая;
--   "C:<строка>:<с байта>:<до байта>:<символ>"   — отрезок строки в цвете вида (К4);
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
    local stop_row, stop_col = d.end_row or row, d.end_col or col
    if stop_row == row + 1 and stop_col == 0 then
      stop_row, stop_col = row, #line
    end
    if d.hl_group then
      local sym = by[d.hl_group]
      local extra = extra_fields(d, M.COLOR_FIELDS)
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
      local extra = extra_fields(d, M.SYMBOL_FIELDS)
      if extra ~= "" then
        add(("X:%d:метка вне договора: %s"):format(row, extra))
      elseif stop_row ~= row or stop_col <= col then
        add(
          ("X:%d:якорь символа не отрезок строки (%d..%d:%d)"):format(
            row,
            col,
            stop_row,
            stop_col
          )
        )
      else
        add(("S:%d:%d:%d"):format(row, col, stop_col))
      end
    end
  end
  table.sort(out)
  return out
end

-- Проекция ответа эталона ({row, marker, col, len, sym, last, from}) в тех же строках; lines — документ.
function M.expected(callouts, lines)
  local out = {}
  for _, c in ipairs(callouts) do
    out[#out + 1] = ("S:%d:%d:%d"):format(c.row, c.col, c.col + c.len)
    for r = c.row, c.last do
      local start = r == c.row and c.marker or c.from[r - c.row]
      out[#out + 1] = ("C:%d:%d:%d:%s"):format(r, start, #lines[r + 1], c.sym)
    end
  end
  table.sort(out)
  return out
end

-- Запись выноски фикстуры "row:marker:col:len:last:from,from…:sym" → {row, marker, col, len, sym, last,
-- from}. Символ — последним: в нём может быть любой знак.
function M.decode(list)
  local out = {}
  for _, s in ipairs(list or {}) do
    local row, marker, col, len, last, rest, sym =
      s:match("^(%d+):(%d+):(%d+):(%d+):(%d+):([%d,]*):(.+)$")
    assert(row, "запись фикстуры не по формату: " .. s)
    local from = {}
    for n in rest:gmatch("%d+") do
      from[#from + 1] = tonumber(n)
    end
    out[#out + 1] = {
      row = tonumber(row),
      marker = tonumber(marker),
      col = tonumber(col),
      len = tonumber(len),
      sym = sym,
      last = tonumber(last),
      from = from,
    }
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

-- К2: ошибки и предупреждения дочернего Neovim. Источники:
--   1) строки ошибок в :messages — ошибки автокоманд, vim.schedule, таймеров, nvim_buf_attach и
--      decoration provider (их пишет рантайм: «Error …», «E123: …», stack traceback);
--   2) nvim_echo с err = true или с группой ErrorMsg/WarningMsg (через неё пишут vim.notify ERROR и
--      WARN), nvim_err_write и nvim_err_writeln — из кода плагина (lua/md_callouts/ в стеке вызова);
--      их записывает watch_messages(), поставленный до загрузки плагина: текст такого сообщения
--      в :messages не отличить от обычного (находка Э-4 вердикта 7813791596);
--   3) v:errmsg — последняя ошибка, в том числе под silent! и pcall, где :messages её не видит.
-- RUNTIME_NOISE — ошибки рантайма Neovim, а не плагина; у каждой — причина. Остальное — ошибка кейса.
M.RUNTIME_NOISE = {
  {
    "^E31: No such mapping$",
    "ftplugin markdown рантайма: `sil! nunmap <buffer> gO` на каждом FileType после :e! ставит v:errmsg",
  },
}

local function noise(msg)
  for _, n in ipairs(M.RUNTIME_NOISE) do
    if msg:match(n[1]) then
      return true
    end
  end
  return false
end

-- Код плагина в стеке вызова (уровни выше обёртки).
local function from_plugin()
  for level = 3, 60 do
    local info = debug.getinfo(level, "S")
    if not info then
      return false
    end
    if info.source:find("/lua/md_callouts/", 1, true) then
      return true
    end
  end
  return false
end

-- Сообщения плагина с уровнем ошибки и предупреждения, записанные обёртками (модуль загружен один
-- раз на дочерний Neovim).
local messages = {}

-- Обёртки сообщений: ставятся в дочернем Neovim до загрузки плагина (exam.child, boot).
function M.watch_messages()
  local api = vim.api
  local function note(level, text)
    messages[#messages + 1] = level .. ": " .. text
  end
  local echo = api.nvim_echo
  api.nvim_echo = function(chunks, history, opts)
    local level
    if type(opts) == "table" and opts.err then
      level = "ошибка"
    end
    local text = {}
    for _, c in ipairs(type(chunks) == "table" and chunks or {}) do
      text[#text + 1] = tostring(c[1])
      if c[2] == "ErrorMsg" then
        level = "ошибка"
      elseif c[2] == "WarningMsg" and not level then
        level = "предупреждение"
      end
    end
    if level and from_plugin() then
      note(level, "nvim_echo " .. table.concat(text))
    end
    return echo(chunks, history, opts)
  end
  for _, name in ipairs({ "nvim_err_write", "nvim_err_writeln" }) do
    local orig = api[name]
    if orig then
      api[name] = function(text)
        if from_plugin() then
          note("ошибка", name .. " " .. tostring(text))
        end
        return orig(text)
      end
    end
  end
end

function M.clear_errors()
  vim.cmd("messages clear")
  vim.v.errmsg = ""
  messages = {}
end

function M.errors()
  local out = {}
  for _, l in ipairs(vim.split(vim.fn.execute("messages"), "\n", { plain = true })) do
    if
      (l:match("^E%d+:") or l:find("Error", 1, true) or l:find("stack traceback", 1, true))
      and not noise(l)
    then
      out[#out + 1] = l
    end
  end
  for _, l in ipairs(messages) do
    out[#out + 1] = l
  end
  if vim.v.errmsg ~= "" and not noise(vim.v.errmsg) then
    out[#out + 1] = "v:errmsg: " .. vim.v.errmsg
  end
  return out
end

-- К5: взведённые таймеры — активные таймеры libuv (vim.defer_fn, vim.uv.new_timer) и таймеры
-- timer_start (timer_info(): libuv их не видит — находка Э-4). После сходимости их не больше, чем
-- до setup: отложенная работа плагина кончилась, «дальше не меняются» держится без срока.
function M.timers()
  local n = 0
  vim.uv.walk(function(h)
    if h:get_type() == "timer" and h:is_active() then
      n = n + 1
    end
  end)
  return n + #vim.fn.timer_info()
end

-- Барьер снимка экрана: tree-sitter буфера — как у только что открытого документа (так его видит процесс
-- раскраски с нуля). Разбор с нуля, а не инкрементальный: у 0.12.7 инкрементальный разбор markdown_inline
-- расходится с разбором с нуля (закон test_reveal_law, зерно 4000059: лишний backslash_escape). Новый
-- подсветчик: его кэш скрытия переживает правку — 0.13.0 после правки LSP помнит строку без скрытия
-- (Э3, зерно 4000077), 0.12.7 после undo держит метку conceal_lines на чужой строке (Э3, зерно 4000004).
-- Без плагина эти экраны расходятся так же — это Neovim. Состояние плагина барьер не трогает.
-- stop — без автокоманд: иначе он отдаёт буфер синтаксису (FileType группы syntaxset, ~9 мс на снимок),
-- а start тут же забирает обратно.
local function reparse(buf)
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not (ok and parser) then
    return
  end
  local highlighted = vim.treesitter.highlighter.active[buf] ~= nil
  if highlighted then
    vim.cmd("noautocmd lua vim.treesitter.stop(" .. buf .. ")")
  end
  parser:invalidate(true)
  parser:parse(true)
  if highlighted then
    vim.treesitter.start(buf)
  end
end

-- Деревья tree-sitter разбора строкой: язык, узлы с местами; порядок деревьев постоянный.
local function trees(parser)
  local out = {}
  local function node_text(node)
    local parts = { ("(%s %d:%d-%d:%d"):format(node:type(), node:range()) }
    for child in node:iter_children() do
      parts[#parts + 1] = node_text(child)
    end
    return table.concat(parts, " ") .. ")"
  end
  parser:for_each_tree(function(tree, language_tree)
    out[#out + 1] = language_tree:lang() .. " " .. node_text(tree:root())
  end)
  table.sort(out)
  return table.concat(out, "\n")
end

-- Барьер закона экрана без лишней перерисовки: разбор буфера разошёлся с разбором того же текста
-- с нуля — reparse и redraw!; не разошёлся — экран не трогается (принудительная перерисовка спрятала
-- бы перерисовку, которую обязан заказать сам плагин).
function M.reparse_diverged(buf)
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not (ok and parser) then
    return
  end
  parser:parse(true)
  local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n") .. "\n"
  local fresh = vim.treesitter.get_string_parser(text, parser:lang())
  fresh:parse(true)
  if trees(parser) ~= trees(fresh) then
    reparse(buf)
    vim.cmd("redraw!")
  end
end

-- Текст окна win на экране: строки ячеек (барьер reparse и redraw! перед снимком).
function M.window_text(win)
  local api = vim.api
  reparse(api.nvim_win_get_buf(win))
  vim.cmd("redraw!")
  local pos = api.nvim_win_get_position(win)
  local out = {}
  for r = 1, api.nvim_win_get_height(win) do
    local row = {}
    for c = 1, api.nvim_win_get_width(win) do
      row[c] = vim.fn.screenstring(pos[1] + r, pos[2] + c)
    end
    out[r] = table.concat(row)
  end
  return out
end

-- Вид окна, который нужен, чтобы повторить его экран в другом процессе.
function M.window_view(win)
  local api = vim.api
  local view = api.nvim_win_call(win, vim.fn.winsaveview)
  return {
    width = api.nvim_win_get_width(win),
    height = api.nvim_win_get_height(win),
    view = { topline = view.topline, lnum = view.lnum, col = view.col, leftcol = view.leftcol },
    current = api.nvim_get_current_win() == win,
    wo = { conceallevel = vim.wo[win].conceallevel, concealcursor = vim.wo[win].concealcursor },
  }
end

-- Экран раскраски с нуля: те же строки в новом буфере, окно того же размера, вида и опций
-- (плавающее, в левом верхнем углу; текущее — если текущим было исходное).
function M.render_screen(lines, view)
  local api = vim.api
  local buf = M.open(lines)
  local win = api.nvim_open_win(buf, view.current, {
    relative = "editor",
    row = 0,
    col = 0,
    width = view.width,
    height = view.height,
  })
  for k, v in pairs(view.wo) do
    vim.wo[win][k] = v
  end
  api.nvim_win_call(win, function()
    vim.fn.winrestview(view.view)
  end)
  local text = M.window_text(win)
  api.nvim_win_close(win, true)
  api.nvim_buf_delete(buf, { force = true })
  return text
end

-- Э3: цепочка случайных правок по зерну в буфере файла .md (нужен для :e!). Шаги ведёт родитель
-- (tests/e2e/test_edits.lua): эта сторона правит, раскраску с нуля считает другой процесс Neovim
-- (находка Н1 вердикта 7811418625: эталон в том же процессе мог перерисовать проверяемый буфер).
-- Каждая правка — свой блок отмены (undo снимает одну правку, а не всю цепочку с документом).
-- Рядом всегда открыт второй буфер markdown — свидетель: часть правок идёт, когда текущий он, и его
-- метки обязаны остаться прежними (находка Н3: рисование в текущий буфер вместо правленого).
-- Часть правок идёт, когда у правленого буфера нет окна (находка Э-3): его окно показывает пустой
-- буфер, а правленый остаётся загруженным. Окно правленого — conceallevel 2, concealcursor "nc":
-- экран прячет косую в `\+` (сверка экрана — chain_screen).
-- Состояние текущей цепочки в этом процессе (одна за раз).
local chain

local TOKENS = {
  "! ",
  "? ",
  "& ",
  "!! ",
  "-> ",
  "\\+ ",
  "\\- ",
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
  "x",
}
local FENCES = { "```", "~~~", "````", "   ```", "```lua", "~~~~~~" }

function M.chain_start(seed)
  local gen = require("exam.gen")
  local api = vim.api
  local c = { seed = seed, r = gen.rng(seed), path = vim.fn.tempname() .. ".md" }
  vim.fn.writefile(gen.doc(seed), c.path)
  vim.cmd("silent edit " .. vim.fn.fnameescape(c.path))
  c.buf = api.nvim_get_current_buf()
  c.win = api.nvim_get_current_win()
  vim.wo[c.win].conceallevel, vim.wo[c.win].concealcursor = 2, "nc"
  c.blank = api.nvim_create_buf(false, true)
  -- свидетель — в своём окне рядом; текущим окно делают правки «сменить текущий буфер»
  vim.cmd("silent botright new")
  c.witness = api.nvim_get_current_buf()
  c.wwin = api.nvim_get_current_win()
  api.nvim_buf_set_lines(c.witness, 0, -1, false, gen.doc(seed + 1))
  vim.bo[c.witness].buftype = "nofile"
  vim.bo[c.witness].filetype = "markdown"
  api.nvim_set_current_win(c.win)
  chain = c
  return { lines = M.chain_lines(), witness = api.nvim_buf_get_lines(c.witness, 0, -1, false) }
end

function M.chain_lines()
  local c = chain
  return vim.api.nvim_buf_get_lines(c.buf, 0, -1, false)
end

-- Проекции правленого буфера и свидетеля.
function M.chain_state()
  local c = chain
  return { buf = M.projection(c.buf), witness = M.projection(c.witness), timers = M.timers() }
end

-- Экран окна правленого буфера и его вид (nil — у буфера сейчас нет окна).
function M.chain_screen()
  local c = chain
  if vim.api.nvim_win_get_buf(c.win) ~= c.buf then
    return nil
  end
  return { text = M.window_text(c.win), view = M.window_view(c.win) }
end

-- Конец цепочки без pcall: ошибка плагина при удалении буфера (BufDelete, отцепление) — ошибка
-- кейса, а не тишина (находка Э-4).
function M.chain_done()
  local c = chain
  local api = vim.api
  if #api.nvim_list_wins() > 1 then
    vim.cmd("silent only!")
  end
  for _, b in ipairs({ c.witness, c.buf, c.blank }) do
    if api.nvim_buf_is_valid(b) then
      api.nvim_buf_delete(b, { force = true })
    end
  end
  os.remove(c.path)
  chain = nil
end

-- Один шаг: случайная правка (или несколько за такт); ответ — что сделано и строки буфера.
function M.chain_step()
  local c = chain
  local gen = require("exam.gen")
  local r, api, buf = c.r, vim.api, c.buf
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
  -- команда в правленом буфере; ошибка команды (и автокоманды плагина) — ошибка шага (Н9)
  local function cmd(s)
    api.nvim_buf_call(buf, function()
      vim.cmd("silent " .. s)
    end)
  end
  local function some_lines()
    local out = gen.doc(c.seed * 7 + r.int(100000))
    return vim.list_slice(out, 1, math.min(#out, r.int(4)))
  end
  local edits -- правки, которые можно сложить в один такт
  edits = {
    function() -- вставка строки
      local at = r.int(api.nvim_buf_line_count(buf) + 1) - 1
      local l = gen.doc(c.seed * 7 + r.int(100000))[1] or ""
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
      local c0, t = col(lines()[at + 1]), r.pick(TOKENS)
      api.nvim_buf_set_text(buf, at, c0, at, c0, { t })
      return ("вставка %s в %d:%d"):format(vim.inspect(t), at, c0)
    end,
    function() -- вставка текста в несколько строк внутрь строки
      local at = row()
      local c0 = col(lines()[at + 1])
      local t = { r.pick(TOKENS), r.pick(TOKENS) .. "x", r.pick(TOKENS) }
      api.nvim_buf_set_text(buf, at, c0, at, c0, t)
      return ("вставка %s в %d:%d"):format(vim.inspect(t), at, c0)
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
      local c0 = col(lines()[at + 1])
      api.nvim_buf_set_text(buf, at, c0, at, c0, { "", "" })
      return ("разрыв строки %d:%d"):format(at, c0)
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
  }
  local ops = vim.list_extend(vim.list_slice(edits), {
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
    function() -- замена всего буфера (форматтер)
      api.nvim_buf_set_lines(buf, 0, -1, false, gen.doc(c.seed * 13 + r.int(100000)))
      return "замена всего буфера"
    end,
    function() -- файл изменился на диске, :e! перечитывает как правку (undoreload: можно отменить)
      vim.fn.writefile(gen.doc(c.seed * 17 + r.int(100000)), c.path)
      cmd("edit!")
      return ":e! (файл переписан)"
    end,
    function() -- :e! без истории отмены (undoreload=0, как у файла больше undoreload строк)
      vim.fn.writefile(gen.doc(c.seed * 19 + r.int(100000)), c.path)
      local keep = vim.o.undoreload
      vim.o.undoreload = 0
      cmd("edit!")
      vim.o.undoreload = keep
      return ":e! без отмены (файл переписан)"
    end,
    function() -- Н2: несколько правок за один такт, без возврата в цикл событий
      local done = {}
      for _ = 1, 1 + r.int(3) do
        done[#done + 1] = r.pick(edits)()
      end
      return "за такт: " .. table.concat(done, "; ")
    end,
    function() -- Н2: одна команда правит много строк (:g и :s)
      local t = r.pick({ "!", "?", "-", "x", "`", ">" })
      if r.chance(0.5) then
        cmd(("keeppatterns g/%s/d"):format(vim.fn.escape(t, "/\\")))
        return ":g/" .. t .. "/d"
      end
      cmd(
        ("keeppatterns %%s/%s/%s/ge"):format(
          vim.fn.escape(t, "/\\"),
          r.pick({ "!!", "\\\\+", "?" })
        )
      )
      return ":%s/" .. t .. "/…/ge"
    end,
    function() -- Н2: правки LSP (apply_text_edits): несколько непересекающихся отрезков за такт
      local n = api.nvim_buf_line_count(buf)
      local text_edits, seen = {}, {}
      for _ = 1, 1 + r.int(3) do
        local at = r.int(n) - 1
        if not seen[at] then
          seen[at] = true
          text_edits[#text_edits + 1] = {
            range = { start = { line = at, character = 0 }, ["end"] = { line = at, character = 0 } },
            newText = r.pick(TOKENS),
          }
        end
      end
      vim.lsp.util.apply_text_edits(text_edits, buf, "utf-8")
      return ("LSP: %d правок"):format(#text_edits)
    end,
    function() -- Э-3: правленый буфер уходит из окна (правки идут без окна) и возвращается
      if api.nvim_win_get_buf(c.win) == buf then
        api.nvim_win_set_buf(c.win, c.blank)
        return "правленый без окна"
      end
      api.nvim_win_set_buf(c.win, buf)
      vim.wo[c.win].conceallevel, vim.wo[c.win].concealcursor = 2, "nc"
      return "правленый снова в окне"
    end,
    function() -- Н3: правки дальше идут, когда текущий — другой буфер (или снова правленый)
      if api.nvim_get_current_win() == c.win then
        api.nvim_set_current_win(c.wwin)
        return "текущий — свидетель"
      end
      api.nvim_set_current_win(c.win)
      return "текущий — правленый"
    end,
  })
  local what = r.pick(ops)()
  -- конец блока отмены: следующая правка — отдельный шаг undo
  api.nvim_buf_call(buf, function()
    vim.o.undolevels = vim.o.undolevels
  end)
  return { what = what, lines = lines() }
end

return M
