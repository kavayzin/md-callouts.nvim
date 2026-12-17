-- #7. Разбор строки: :MdCallouts inspect (строка курсора) и :<N>MdCallouts inspect (строка N).
-- Решение владельца 7810711940, п. 5: отчёт — эхом в :messages, как встроенный :Inspect; плавающих
-- окон нет. Отчёт — только туда, куда его просили (К2): не ошибкой и не предупреждением — эхо с
-- err = true или группой ErrorMsg/WarningMsg роняет кейс (exam.hooks).
-- В отчёте: выноска (символ так, как его пишет vim.inspect, и группа вида MdCallout<имя>) или причина,
-- почему не выноска; наша раскраска строки; чужие метки строки по namespace, безымянные тоже.
-- Только чтение: буфер, метки и опции после разбора прежние.
-- Договор ядра К3: иконку рисует окно, в файле — якорь записи символа (S) и метка цвета (C); раскраску
-- строки отчёт сверяет с проекцией меток, а не с иконкой в метках.
-- Закон: разбор строки и раскраска документа дают одно значение — группы MdCallout* в отчёте те же,
-- что у метки цвета на строке, и строка с якорем называет символ, на случайных документах (генератор
-- #2 с зерном).
-- Быстрый срез (bin/check) — по кейсу на правило; полный объём — bin/exam (exam.full).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child, "case") })

-- В дочернем Neovim: _G.shown(cmd) — текст, который команда добавила в :messages. Ошибки К2 до неё
-- сверяются здесь же: очистка :messages их бы спрятала. Новое окно — ошибка отчёта (решение п. 5).
local SHOWN = [[
  _G.shown = function(cmd)
    local probe = require("exam.probe")
    local errs = probe.errors()
    if #errs > 0 then error("ошибки дочернего Neovim до разбора:\n" .. table.concat(errs, "\n"), 0) end
    probe.clear_errors()
    local wins = #vim.api.nvim_list_wins()
    vim.cmd(cmd)
    if #vim.api.nvim_list_wins() ~= wins then
      error("разбор открыл окно: отчёт — в :messages (решение владельца 7810711940, п. 5)", 0)
    end
    return vim.fn.execute("messages")
  end
]]

local function open(lines)
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  child.bo.filetype = "markdown"
end

-- Отчёт о строке lnum (с 1): курсор на ней или, с range, — где угодно.
local function inspect(lnum, range)
  child.lua(SHOWN)
  if range then
    return child.lua("return shown(...)", { lnum .. "MdCallouts inspect" })
  end
  child.api.nvim_win_set_cursor(0, { lnum, 0 })
  return child.lua("return shown('MdCallouts inspect')")
end

local function groups(text)
  local set = {}
  for g in text:gmatch("MdCallout%u%w*") do
    set[g] = true
  end
  local out = vim.tbl_keys(set)
  table.sort(out)
  return out
end

local function has(text, s)
  eq(
    { has = s, found = text:find(s, 1, true) ~= nil, text = text },
    { has = s, found = true, text = text }
  )
end

local function hasnt(text, s)
  eq(
    { hasnt = s, found = text:find(s, 1, true) ~= nil, text = text },
    { hasnt = s, found = false, text = text }
  )
end

-- Решение владельца 7809742004: обратная косая перед знаком пунктуации ASCII — запись знака.
T["выноска: символ, вид и наша раскраска строки — эхом в :messages; \\+ — вид +, \\! — вид !, \\# без вида # — нет"] = function()
  open({
    "x",
    "",
    "  1. ! купить молоко",
    "",
    "- \\+ solved",
    "",
    "- \\! важно",
    "",
    "- \\# не символ",
  })
  child.setup({ kinds = { ["#"] = false } })
  local r = inspect(3)
  has(r, '"!"')
  has(r, "MdCalloutBang")
  eq(groups(r), { "MdCalloutBang" })
  local plus = inspect(5)
  has(plus, '"+"')
  eq(groups(plus), { "MdCalloutPlus" })
  local bang = inspect(7)
  has(bang, '"!"')
  eq(groups(bang), { "MdCalloutBang" })
  eq(groups(inspect(9)), {})
end

-- Одинаковый ответ на разные причины — не причина. Сравниваем отчёты без текста строки и чисел.
T["не выноска — с причиной, и у разных причин разный текст"] = function()
  open({
    "обычный абзац", -- 1 не пункт
    "", -- 2
    "- ¶ неизвестный символ", -- 3 пункт, слово без вида
    "", -- 4
    "```", -- 5
    "- ! в блоке кода", -- 6 в блоке кода
    "```", -- 7
    "", -- 8
    "- !x слитно", -- 9 символ слит со словом: слово «!x» без вида
    "- обычный пункт", -- 10 слово без вида
  })
  child.setup()
  local reasons = {}
  for _, lnum in ipairs({ 1, 3, 6 }) do
    local line = child.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1]
    local r = inspect(lnum)
    eq({ lnum = lnum, groups = groups(r) }, { lnum = lnum, groups = {} })
    local bare = r:gsub(vim.pesc(line), ""):gsub("%d+", "")
    MiniTest.expect.no_equality(bare:gsub("%s", ""), "")
    for other, text in pairs(reasons) do
      eq(
        { lnum = lnum, other = other, same = bare == text, text = bare },
        { lnum = lnum, other = other, same = false, text = bare }
      )
    end
    reasons[lnum] = bare
  end
  for _, lnum in ipairs({ 9, 10 }) do
    eq({ lnum = lnum, groups = groups(inspect(lnum)) }, { lnum = lnum, groups = {} })
  end
end

T["чужие метки строки по namespace: имя namespace, безымянный — по номеру; :N — строка N, курсор на месте"] = function()
  open({ "- ! a", "- ? b", "x" })
  child.setup()
  local ids = child.lua([[
    local named = vim.api.nvim_create_namespace("exam_other_plugin")
    vim.api.nvim_buf_set_extmark(0, named, 0, 0, { end_col = 1, hl_group = "Comment" })
    -- безымянных несколько, чтобы номер не совпал с числами строки и позиций
    local anon
    for _ = 1, 40 do anon = vim.api.nvim_create_namespace("") end
    vim.api.nvim_buf_set_extmark(0, anon, 0, 2, { virt_text = { { "*", "Comment" } }, virt_text_pos = "eol" })
    return { named = named, anon = anon }
  ]])
  local r = inspect(1)
  has(r, "exam_other_plugin")
  has(r, tostring(ids.anon))
  hasnt(inspect(2), "exam_other_plugin")
  child.api.nvim_win_set_cursor(0, { 3, 0 })
  local ranged = inspect(1, true)
  has(ranged, "exam_other_plugin")
  eq(groups(ranged), { "MdCalloutBang" })
  eq(child.api.nvim_win_get_cursor(0), { 3, 0 })
end

-- render-markdown прячет свои метки на строке курсора (anti_conceal): разбор чужой строки — через range.
if exam.full then
  T["рядом с render-markdown: :N inspect видит его метки на строке выноски, наша раскраска своя"] = function()
    child.lua([[
      vim.opt.rtp:prepend(vim.fn.getcwd() .. "/.deps/render-markdown.nvim")
      vim.cmd("runtime! plugin/render-markdown.lua")
      require("render-markdown").setup({ debounce = 0 })
    ]])
    open({
      "# Заголовок",
      "",
      "- ! купить молоко",
      "- обычный пункт",
      "",
      "конец",
    })
    child.setup()
    child.api.nvim_win_set_cursor(0, { 6, 0 })
    child.lua([[
      vim.cmd("doautocmd CursorMoved")
      local ns = vim.api.nvim_get_namespaces()["render-markdown.nvim"]
      vim.wait(3000, function()
        vim.cmd("redraw!")
        return ns and #vim.api.nvim_buf_get_extmarks(0, ns, { 2, 0 }, { 2, -1 }, {}) > 0
      end, 30)
    ]])
    local r = inspect(3, true)
    has(r, "render-markdown.nvim")
    has(r, '"!"')
    eq(groups(r), { "MdCalloutBang" })
    eq(child.api.nvim_win_get_cursor(0), { 6, 0 })
  end
end

T["разбор только читает: буфер, метки всех namespace и опции окна прежние; и при выключенном плагине"] = function()
  open({ "- ! a", "  продолжение", "- ? b", "x" })
  child.setup()
  local SNAP = [[
    local marks = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
      marks[#marks + 1] = vim.inspect(m, { newline = "", indent = "" })
    end
    return {
      tick = vim.api.nvim_buf_get_changedtick(0),
      lines = vim.api.nvim_buf_get_lines(0, 0, -1, false),
      marks = marks,
      wo = { vim.wo.conceallevel, vim.wo.concealcursor, vim.wo.wrap, vim.wo.list },
      modified = vim.bo.modified,
    }
  ]]
  local before = child.lua(SNAP)
  local rows = exam.full and { 1, 2, 3, 4 } or { 1, 4 }
  for _, lnum in ipairs(rows) do
    inspect(lnum, true)
  end
  eq(child.lua(SNAP), before)
  -- выключенный плагин разбор не включает и не рисует, а разбор отвечает тем же значением
  child.cmd("MdCallouts disable")
  local off = child.lua(SNAP)
  for _, lnum in ipairs(rows) do
    inspect(lnum, true)
  end
  eq(child.lua(SNAP), off)
  eq(groups(inspect(1, true)), { "MdCalloutBang" })
end

-- Закон на случайных документах: для каждой строки группы MdCallout* в отчёте разбора = группы меток
-- цвета на строке (C); строка с якорем (S) — отчёт называет символ так, как его пишет vim.inspect.
T["закон: разбор строки и раскраска документа дают одно значение на случайных документах"] = function()
  -- MD_CALLOUTS_SEED=<зерно> повторяет одно зерно
  local seed = tonumber(vim.env.MD_CALLOUTS_SEED)
  local from, count = seed or 1, seed and 1 or (exam.full and 400 or 5)
  child.setup()
  child.lua(SHOWN)
  local fails = child.lua(
    [==[
    local from, count = ...
    local gen, probe = require("exam.gen"), require("exam.probe")
    local function set(t)
      local out = vim.tbl_keys(t)
      table.sort(out)
      return table.concat(out, ",")
    end
    local fails = {}
    for seed = from, from + count - 1 do
      local lines = gen.doc(seed)
      local buf = probe.open(lines)
      vim.api.nvim_set_current_buf(buf)
      local mine, sym, anchored = {}, {}, {}
      for _, s in ipairs(probe.projection(buf)) do
        local r, sy = s:match("^C:(%d+):%d+:%d+:(.*)$")
        if r then
          r = tonumber(r)
          mine[r] = mine[r] or {}
          mine[r]["MdCallout" .. probe.KINDS[sy].name] = true
          sym[r] = sy
        end
        r = s:match("^S:(%d+):")
        if r then anchored[tonumber(r)] = true end
      end
      for row = 0, #lines - 1 do
        local text = shown((row + 1) .. "MdCallouts inspect")
        local got = {}
        for g in text:gmatch("MdCallout%u%w*") do got[g] = true end
        local bad = set(got) ~= set(mine[row] or {})
            and ("группы отчёта {%s}, группы меток {%s}"):format(set(got), set(mine[row] or {}))
          or (anchored[row] and not text:find(vim.inspect(sym[row]), 1, true)
            and ("отчёт не называет символ " .. vim.inspect(sym[row])))
        if bad then
          fails[#fails + 1] = ("зерно %d, строка %d: %s\n--- отчёт ---\n%s\n--- документ ---\n%s"):format(
            seed, row + 1, bad, text, table.concat(lines, "⏎\n"))
          break
        end
      end
      vim.api.nvim_buf_delete(buf, { force = true })
      if #fails >= 3 then break end
    end
    return fails
  ]==],
    { from, count }
  )
  exam.fail_if(fails, "разбор строки расходится с раскраской")
end

return T
