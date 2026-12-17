-- #7. Разбор строки: :MdCallouts inspect (строка курсора) и :<N>MdCallouts inspect (строка N).
-- Отчёт — то, что пользователь видит: вывод сообщений и текст плавающих окон, открытых командой.
-- В отчёте: выноска (символ так, как его пишет vim.inspect, и группа вида MdCallout<имя>) или причина,
-- почему не выноска; наша раскраска строки; чужие метки строки по namespace, безымянные тоже.
-- Только чтение: буфер, метки и опции после разбора прежние.
-- Закон: разбор строки и раскраска документа дают одно значение — группы MdCallout* в отчёте те же,
-- что у наших меток на строке, на случайных документах (генератор #2 с зерном).
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.boot(24, 120)
    end,
    post_once = child.stop,
  },
})

-- В дочернем Neovim: _G.shown(cmd) — текст, который показала команда (сообщения и плавающие окна,
-- открытые ею; окна закрываются). Ошибка команды — тоже текст.
local SHOWN = [[
  _G.shown = function(cmd)
    local before = {}
    for _, w in ipairs(vim.api.nvim_list_wins()) do before[w] = true end
    local ok, res = pcall(vim.api.nvim_exec2, cmd, { output = true })
    local parts = { ok and res.output or ("ошибка: " .. tostring(res)) }
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if not before[w] and vim.api.nvim_win_get_config(w).relative ~= "" then
        local buf = vim.api.nvim_win_get_buf(w)
        parts[#parts + 1] = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
        vim.api.nvim_win_close(w, true)
      end
    end
    return table.concat(parts, "\n")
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

T["выноска: символ, вид и наша раскраска строки"] = function()
  open({ "x", "  1. ! купить молоко" })
  child.setup()
  local r = inspect(2)
  has(r, '"!"')
  has(r, "MdCalloutBang")
  eq(groups(r), { "MdCalloutBang" })
end

-- Одинаковый ответ на разные причины — не причина. Сравниваем отчёты без текста строки и чисел.
T["не выноска — с причиной, и у разных причин разный текст"] = function()
  open({
    "обычный абзац", -- 1 не пункт
    "", -- 2
    "- # неизвестный символ", -- 3 символ без вида
    "", -- 4
    "-! без пробела", -- 5 нет пробела после маркера
    "", -- 6
    "```", -- 7
    "- ! в блоке кода", -- 8 в блоке кода
    "```", -- 9
    "", -- 10
    "- !x слитно", -- 11 символ слит со словом: слово «!x» без вида
    "", -- 12
    "- обычный пункт", -- 13 слово без вида
  })
  child.setup()
  local reasons = {}
  for _, lnum in ipairs({ 1, 3, 5, 8 }) do
    local line = child.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1]
    local r = inspect(lnum)
    eq({ lnum = lnum, groups = groups(r) }, { lnum = lnum, groups = {} })
    local bare = r:gsub(vim.pesc(line), ""):gsub("%d+", "")
    expect.no_equality(bare:gsub("%s", ""), "")
    for other, text in pairs(reasons) do
      eq(
        { lnum = lnum, other = other, same = bare == text, text = bare },
        { lnum = lnum, other = other, same = false, text = bare }
      )
    end
    reasons[lnum] = bare
  end
  for _, lnum in ipairs({ 11, 13 }) do
    eq({ lnum = lnum, groups = groups(inspect(lnum)) }, { lnum = lnum, groups = {} })
  end
end

-- Решение владельца 7809742004: обратная косая перед знаком пунктуации ASCII — запись знака.
T["экранированный символ: \\+ — выноска вида +, \\! — выноска вида !, \\# без вида # — нет"] = function()
  open({ "- \\+ solved", "", "- \\! важно", "", "- \\# не символ" })
  child.setup({ kinds = { ["+"] = { name = "Plus", icon = "+" } } })
  local plus = inspect(1)
  has(plus, '"+"')
  has(plus, "MdCalloutPlus")
  eq(groups(plus), { "MdCalloutPlus" })
  local bang = inspect(3)
  has(bang, '"!"')
  eq(groups(bang), { "MdCalloutBang" })
  eq(groups(inspect(5)), {})
end

T["чужие метки строки по namespace: имя namespace, безымянный — по номеру"] = function()
  open({ "- ! a", "- ? b" })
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
end

-- render-markdown прячет свои метки на строке курсора (anti_conceal): разбор чужой строки — через range.
T["рядом с render-markdown: :N inspect видит его метки на строке выноски, наша раскраска своя"] = function()
  child.lua([[
    vim.opt.rtp:prepend(vim.fn.getcwd() .. "/.deps/render-markdown.nvim")
    vim.cmd("runtime! plugin/render-markdown.lua")
    require("render-markdown").setup({})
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

T["разбор только читает: буфер, метки всех namespace и опции окна прежние"] = function()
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
  for lnum = 1, 4 do
    inspect(lnum)
    inspect(lnum, true)
  end
  child.api.nvim_win_set_cursor(0, { 1, 0 })
  eq(child.lua(SNAP), before)
  -- выключенный плагин разбор не включает и не рисует
  child.cmd("MdCallouts disable")
  local off = child.lua(SNAP)
  for lnum = 1, 4 do
    inspect(lnum)
    inspect(lnum, true)
  end
  child.api.nvim_win_set_cursor(0, { 1, 0 })
  eq(child.lua(SNAP), off)
end

-- Закон на случайных документах: для каждой строки группы MdCallout* в отчёте разбора = группы наших
-- меток на строке (иконка и цвет). Строка с иконкой — отчёт называет символ, как его пишет vim.inspect.
T["закон: разбор строки и раскраска документа дают одно значение на случайных документах"] = function()
  -- MD_CALLOUTS_SEED=<зерно> повторяет одно зерно
  local seed = tonumber(vim.env.MD_CALLOUTS_SEED)
  local from, count = seed or 1, seed and 1 or (exam.full and 400 or 40)
  child.setup()
  child.lua(SHOWN)
  local fails = child.lua(
    [==[
    local from, count = ...
    local gen, probe = require("exam.gen"), require("exam.probe")
    local id = vim.api.nvim_get_namespaces().md_callouts
    local function set(t)
      local out = vim.tbl_keys(t)
      table.sort(out)
      return table.concat(out, ",")
    end
    local fails = {}
    for seed = from, from + count - 1 do
      local lines = gen.doc(seed)
      vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
      vim.bo.filetype = "markdown"
      local want_proj = probe.render(lines)
      vim.wait(500, function() return probe.same(probe.projection(0), want_proj) end, 10)
      for row = 0, #lines - 1 do
        local mine, sym = {}, nil
        for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, id, { row, 0 }, { row, -1 }, { details = true, overlap = true })) do
          local d = m[4]
          local g = d.hl_group or (d.virt_text and d.virt_text[#d.virt_text][2])
          if g then mine[g] = true end
        end
        for _, s in ipairs(probe.projection(0, row, row)) do
          local r, _, sy = s:match("^I:(%d+):(%d+):(.*)$")
          if r and tonumber(r) == row then sym = sy end
        end
        vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
        local text = shown("MdCallouts inspect")
        local got = {}
        for g in text:gmatch("MdCallout%u%w*") do got[g] = true end
        local bad = set(got) ~= set(mine) and ("группы отчёта {%s}, группы меток {%s}"):format(set(got), set(mine))
          or (sym and not text:find(vim.inspect(sym), 1, true) and ("отчёт не называет символ " .. vim.inspect(sym)))
        if bad then
          fails[#fails + 1] = ("зерно %d, строка %d: %s\n--- отчёт ---\n%s\n--- документ ---\n%s"):format(
            seed, row + 1, bad, text, table.concat(lines, "⏎\n"))
          break
        end
      end
      if #fails >= 3 then break end
    end
    return fails
  ]==],
    { from, count }
  )
  exam.fail_if(fails, "разбор строки расходится с раскраской")
end

return T
