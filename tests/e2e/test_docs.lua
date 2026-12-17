-- Справка и README (#8, критерии 2 и 3): примеры берутся из самих файлов и исполняются в дочернем
-- Neovim; таблица видов по умолчанию сверяется с тем, что рисует setup() без настроек, — справка
-- не становится вторым местом правил. Что нарисовано — по договору ядра (tests/exam/probe.lua): выноска —
-- якорь записи символа (К3), группа — метка цвета (К4), иконка — на экране (К3: её рисует окно, в метках
-- её нет).
-- Где тест ищет в файлах:
--   doc/md-callouts.txt — примеры: блоки vimdoc «>lua … <»; таблица видов — строки
--     «<символ> MdCallout<Имя> <иконка>» в разделе с тегом *md-callouts-defaults* до следующей «===»;
--   README.md — примеры: блоки ```lua; таблица видов — строки «| символ | MdCallout<Имя> | иконка |»
--     под заголовком «## Виды по умолчанию». Обратные кавычки вокруг ячеек допустимы.
local MiniTest = require("mini.test")
local expect, eq = MiniTest.expect, MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local ROOT = vim.fn.getcwd()
local HELP = ROOT .. "/doc/md-callouts.txt"
local README = ROOT .. "/README.md"

local T = MiniTest.new_set({ hooks = exam.hooks(child) })

local function read(path)
  if vim.fn.filereadable(path) == 0 then
    error(("нет файла %s"):format(path), 0)
  end
  return vim.fn.readfile(path)
end

-- Блоки lua справки: строка, кончающаяся «>lua», открывает; «<» в начале или строка без отступа закрывает.
local function help_blocks()
  local out, cur = {}, nil
  for _, l in ipairs(read(HELP)) do
    if cur then
      if l:match("^<") or l:match("^%S") then
        out[#out + 1] = table.concat(cur, "\n")
        cur = nil
      else
        cur[#cur + 1] = l
      end
    end
    if not cur and l:match(">lua%s*$") then
      cur = {}
    end
  end
  if cur then
    out[#out + 1] = table.concat(cur, "\n")
  end
  return out
end

local function readme_blocks()
  local out = {}
  for block in table.concat(read(README), "\n"):gmatch("```lua\n(.-)\n```") do
    out[#out + 1] = block
  end
  return out
end

local function strip(s)
  return vim.trim(s):gsub("^`(.*)`$", "%1")
end

-- Таблица видов: { [символ] = { group, icon } }.
local function help_table()
  local out, inside = {}, false
  for _, l in ipairs(read(HELP)) do
    if l:find("*md-callouts-defaults*", 1, true) then
      inside = true
    elseif inside and l:match("^===") then
      break
    elseif inside then
      local sym, group, icon = l:match("^%s*(%S+)%s+`?(MdCallout%u%w*)`?%s+(%S+)")
      if sym then
        out[strip(sym)] = { group, strip(icon) }
      end
    end
  end
  return out
end

local function readme_table()
  local out, inside = {}, false
  for _, l in ipairs(read(README)) do
    if l:match("^## ") then
      inside = vim.startswith(l, "## Виды по умолчанию")
    elseif inside and l:match("^|") then
      local cells = vim.split(l, "|", { plain = true })
      local sym, group, icon = strip(cells[2] or ""), strip(cells[3] or ""), strip(cells[4] or "")
      if group:match("^MdCallout%u%w*$") then
        out[sym] = { group, icon }
      end
    end
  end
  return out
end

-- Исполнить блок в дочернем Neovim: инструкции как есть; выражение — спецификация lazy.nvim, её opts
-- уходят в setup, как это делает lazy.nvim. Ответ — "" или текст ошибки.
local function run_block(block)
  child.boot()
  return child.lua(
    [[
    local block = ...
    local chunk = loadstring(block)
    if not chunk then
      local expr, err = loadstring("return " .. block)
      if not expr then
        return "не lua: " .. tostring(err)
      end
      chunk = function()
        local spec = expr()
        if spec.opts ~= nil then
          require("md_callouts").setup(spec.opts)
        end
      end
    end
    local ok, err = pcall(chunk)
    return ok and "" or tostring(err)
  ]],
    { block }
  )
end

local function run_all(blocks, where)
  if #blocks == 0 then
    error(where .. ": нет примеров lua", 0)
  end
  local fails = {}
  for i, b in ipairs(blocks) do
    local err = run_block(b)
    if err ~= "" then
      fails[#fails + 1] = ("%s, блок %d: %s\n%s"):format(where, i, err, b)
    end
  end
  exam.fail_if(fails, "примеры не исполняются")
end

-- Выноски в буферах «- <строка> x»: { [строка] = { группа цвета, иконка на экране } } — только те,
-- где на строке 0 есть якорь символа (К3).
local function callouts(items)
  return child.lua(
    [[
    local out = {}
    for _, s in ipairs(...) do
      vim.cmd("enew")
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "- " .. s .. " x", "" })
      vim.bo.filetype = "markdown"
      vim.cmd("normal! G") -- на строке курсора иконка снята по умолчанию (#4)
      local id = vim.api.nvim_get_namespaces().md_callouts
      local anchor, group = false, nil
      local found = id and vim.api.nvim_buf_get_extmarks(0, id, { 0, 0 }, { 0, -1 }, { details = true }) or {}
      for _, m in ipairs(found) do
        if m[4].hl_group then
          group = m[4].hl_group
        else
          anchor = true
        end
      end
      if anchor then
        vim.cmd("redraw!")
        local cells = {}
        for c = 1, vim.o.columns do cells[#cells + 1] = vim.fn.screenstring(1, c) end
        local line = table.concat(cells):gsub("%s+$", "")
        -- «- » + пробелы + иконка + « x»: иконка — что между ними
        local icon = line:match("^%- (.-) x$")
        out[s] = { group or "нет цвета", icon and vim.trim(icon) or ("экран: " .. line) }
      end
    end
    return out
  ]],
    { items }
  )
end

T[":help md-callouts находит тег справки плагина"] = function()
  read(HELP)
  child.boot()
  local name = child.lua(
    [[
    local root = ...
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir .. "/doc", "p")
    for _, f in ipairs(vim.fn.glob(root .. "/doc/*.txt", false, true)) do
      vim.fn.writefile(vim.fn.readfile(f), dir .. "/doc/" .. vim.fn.fnamemodify(f, ":t"))
    end
    vim.cmd.helptags(dir .. "/doc")
    vim.opt.runtimepath:prepend(dir)
    vim.cmd("help md-callouts")
    return { vim.fn.expand("%:t"), vim.api.nvim_get_current_line() }
  ]],
    { ROOT }
  )
  eq(name[1], "md-callouts.txt")
  -- курсор на самом теге, а не на ближайшем по похожести (*md-callouts.txt*)
  expect.no_equality(name[2]:find("*md-callouts*", 1, true), nil)
end

T["каждый пример lua из справки исполняется без ошибок"] = function()
  run_all(help_blocks(), "doc/md-callouts.txt")
end

T["каждый lua-блок README исполняется без ошибок"] = function()
  run_all(readme_blocks(), "README.md")
end

-- Виды, которые рисует setup() без настроек: символы — знаки пунктуации ASCII, как есть и с косой.
-- Считается один раз на файл: обе таблицы сверяются с одним ответом.
local defaults
local function default_kinds()
  if defaults then
    return defaults
  end
  child.boot()
  child.lua([[require("md_callouts").setup()]])
  local items = {}
  for b = 33, 126 do
    local c = string.char(b)
    if c:match("%p") then
      items[#items + 1] = c
      items[#items + 1] = "\\" .. c
    end
  end
  local out = {}
  for s, v in pairs(callouts(items)) do
    out[s:gsub("^\\", "")] = v
  end
  defaults = out
  return out
end

local function check_table(tbl, where)
  if next(tbl) == nil then
    error(where .. ": нет таблицы видов по умолчанию", 0)
  end
  local got = default_kinds()
  local fails = {}
  for sym, v in pairs(tbl) do
    if not got[sym] then
      fails[#fails + 1] = ("%s: в таблице %q, а setup() его не рисует"):format(
        where,
        sym
      )
    elseif got[sym][1] ~= v[1] or got[sym][2] ~= v[2] then
      fails[#fails + 1] = ("%s: %q в таблице %s %s, рисуется %s %q"):format(
        where,
        sym,
        v[1],
        v[2],
        got[sym][1],
        got[sym][2]
      )
    end
  end
  for sym in pairs(got) do
    if not tbl[sym] then
      fails[#fails + 1] = ("%s: setup() рисует %q, в таблице его нет"):format(
        where,
        sym
      )
    end
  end
  exam.fail_if(fails, "таблица видов расходится с умолчанием")
end

T["таблица видов по умолчанию в справке — это виды setup() без настроек"] = function()
  check_table(help_table(), "doc/md-callouts.txt")
end

T["таблица видов по умолчанию в README — это виды setup() без настроек"] = function()
  check_table(readme_table(), "README.md")
end

-- Настройка друга (#8): 11 символов; + и - пишутся с косой (#2, 7809742004).
local FRIEND = { "!", "?", "@", "\\+", "~", "!!", "^", "$", "&", "->", "\\-" }

T["пример переноса настройки друга из справки: все 11 символов — выноски"] = function()
  local best = {}
  for _, b in ipairs(help_blocks()) do
    if run_block(b) == "" then
      local got = callouts(FRIEND)
      if vim.tbl_count(got) > vim.tbl_count(best) then
        best = got
      end
    end
  end
  local missing = vim.tbl_filter(function(s)
    return not best[s]
  end, FRIEND)
  eq(missing, {})
end

T[":checkhealth md_callouts после установки по README — без ошибок и предупреждений"] = function()
  local spec
  for _, b in ipairs(readme_blocks()) do
    local expr = loadstring("return " .. b)
    local ok, v = pcall(expr or error)
    if ok and type(v) == "table" and type(v[1]) == "string" then
      spec = v
    end
  end
  if not spec then
    error("README.md: нет lua-блока со спецификацией lazy.nvim", 0)
  end
  eq(type(spec.opts), "table")
  child.boot()
  child.lua([[require("md_callouts").setup(...)]], { spec.opts })
  local lines = child.lua([[
    vim.cmd("checkhealth md_callouts")
    -- отчёт пишется асинхронно: ждём строк проверки
    vim.wait(5000, function()
      for _, l in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
        if l:match("^%- ") then
          return true
        end
      end
    end, 10)
    return vim.api.nvim_buf_get_lines(0, 0, -1, false)
  ]])
  local bad = vim.tbl_filter(function(l)
    return l:match("ERROR") or l:match("WARNING")
  end, lines)
  eq(bad, {})
  expect.no_equality(#vim.tbl_filter(function(l)
    return l:match("OK")
  end, lines), 0)
end

return T
