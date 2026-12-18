-- Э7. Мутанты: каждое правило плагина обязано уронить хотя бы один тест быстрого среза.
-- Мутант — одна правка одного места кода в lua/md_callouts/{domain,application,infrastructure,interface}
-- и в фасаде lua/md_callouts/init.lua (правила перерисовки живут не только в домене — находка Н7
-- вердикта 7811418625; setup, disable и защита от повторной установки — в interface и фасаде —
-- находка Э-6 вердикта 7813791596):
--   сравнение (== ~= < <= > >=), связка (and/or — только словом целиком), отрицание (not),
--   истина (true/false), целое число (n → n + 1), арифметика (+ - * / % — бинарные),
--   длина (#x → 1+#x), строка ("abc" → "", "" → "_"), шаблон Lua в строке (%a → %A и другие
--   классы, ^ и $ по краям, * + - ?), поле таблицы (t.f → t.f_mutant), удалённый оператор (строка
--   вызова или присваивания без `local`, целиком на одной строке, — пустая строка).
-- Комментарии (и многострочные --[[ ]]) и длинные строки [[ ]] не трогаются.
-- Мутанты правят копию дерева во временном каталоге: рабочее дерево не меняется никогда, откат
-- не нужен и прерывание (Ctrl-C, kill) ничего не портит.
-- Эквивалентные мутанты (меняют код, но не поведение) — tests/exam/mutants_equivalent.txt: у каждого
-- обоснование, почему поведение не меняется, и подтверждение оркестратора на гейте execute
-- (решение оркестратора по Н7); запись без подтверждения или которой больше нет в коде — ошибка.
-- Мутант выжил и не записан эквивалентным — тестов на это правило нет: экзамен не сдан.
-- Запуск: bin/exam mutants [N [зерно]] — N мутантов по зерну выборки (без N — все);
--         bin/exam mutants list — только перечислить мутантов.
-- Срез гоняется без MD_CALLOUTS_SEED и MD_CALLOUTS_EXAM оболочки: зерно, оставленное в оболочке, не
-- сжимает его до одного документа (находка Н8).
package.path = vim.fn.getcwd() .. "/tests/?.lua;" .. package.path
local root = vim.fn.getcwd()
local RINGS = {
  "lua/md_callouts/domain",
  "lua/md_callouts/application",
  "lua/md_callouts/infrastructure",
  "lua/md_callouts/interface",
}
local FACADE = "lua/md_callouts/init.lua"
local EQUIVALENT = "tests/exam/mutants_equivalent.txt"

local files = {}
for _, ring in ipairs(RINGS) do
  vim.list_extend(files, vim.fn.globpath(root .. "/" .. ring, "**/*.lua", true, true))
end
table.sort(files)
if #files == 0 then
  print(
    "Э7: в "
      .. table.concat(RINGS, ", ")
      .. " нет кода — мутировать нечего"
  )
  os.exit(1)
end
if vim.fn.filereadable(root .. "/" .. FACADE) == 1 then
  files[#files + 1] = root .. "/" .. FACADE
end

local SWAP = {
  ["=="] = "~=",
  ["~="] = "==",
  ["<="] = "<",
  [">="] = ">",
  ["<"] = "<=",
  [">"] = ">=",
  ["and"] = "or",
  ["or"] = "and",
  ["true"] = "false",
  ["false"] = "true",
  ["not"] = "",
}
local ARITH = { ["+"] = "-", ["-"] = "+", ["*"] = "/", ["/"] = "*", ["%"] = "*" }
local CLASS = "acdglpsuwx"

-- Мутации текста строкового литерала (без кавычек): { замена текста, что сделано }.
local function string_mutants(body)
  local out = {}
  if body == "" then
    out[#out + 1] = { "_", '"" → "_"' }
  else
    out[#out + 1] = { "", "строка → пусто" }
  end
  local i = 1
  while i <= #body do
    local c = body:sub(i, i)
    if c == "%" and i < #body then
      local k = body:sub(i + 1, i + 1)
      if CLASS:find(k:lower(), 1, true) then
        local swapped = k == k:lower() and k:upper() or k:lower()
        out[#out + 1] =
          { body:sub(1, i) .. swapped .. body:sub(i + 2), "%" .. k .. " → %" .. swapped }
      end
      i = i + 2
    else
      if (c == "^" and i == 1) or (c == "$" and i == #body) or c == "?" then
        out[#out + 1] = { body:sub(1, i - 1) .. body:sub(i + 1), "убран " .. c }
      elseif c == "*" or c == "+" or c == "-" then
        local to = c == "*" and "+" or "*"
        out[#out + 1] = { body:sub(1, i - 1) .. to .. body:sub(i + 1), c .. " → " .. to }
      end
      i = i + 1
    end
  end
  return out
end

-- Места мутаций строки: { начало, конец, замена, что } вне строк-комментариев. long — открытый
-- длинный комментарий или строка с прошлых строк: уровень знаков = в закрывающей ]=*].
local function sites(line, long)
  local out, i, n = {}, 1, #line
  local function prev_is_operand()
    local j = i - 1
    while j >= 1 and line:sub(j, j):match("%s") do
      j = j - 1
    end
    return j >= 1 and line:sub(j, j):match("[%w_%)%]]") ~= nil
  end
  if long then
    local close = "]" .. long .. "]"
    local e = line:find(close, 1, true)
    if not e then
      return out, long
    end
    i = e + #close
    long = nil
  end
  while i <= n do
    local c = line:sub(i, i)
    local two = line:sub(i, i + 1)
    local open = line:match("^%-%-%[(=*)%[", i) or line:match("^%[(=*)%[", i)
    if open then
      local start = line:find("[", i, true)
      local close = "]" .. open .. "]"
      local e = line:find(close, start + #open + 2, true)
      if not e then
        return out, open
      end
      i = e + #close
    elseif two == "--" then
      break
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= n and line:sub(j, j) ~= c do
        j = j + (line:sub(j, j) == "\\" and 2 or 1)
      end
      for _, m in ipairs(string_mutants(line:sub(i + 1, j - 1))) do
        out[#out + 1] = { i + 1, j - 1, m[1], m[2] }
      end
      i = j + 1
    else
      local word = line:match("^[%a_][%w_]*", i)
      local num = line:match("^%d+", i)
      if word then
        if SWAP[word] and not line:sub(i - 1, i - 1):match("[%w_.:]") then
          out[#out + 1] = { i, i + #word - 1, SWAP[word], word .. " → " .. SWAP[word] }
        elseif line:sub(i - 1, i - 1) == "." and line:sub(i - 2, i - 2) ~= "." then
          out[#out + 1] = { i, i + #word - 1, word .. "_mutant", "поле ." .. word }
        end
        i = i + #word
      elseif num then
        if not line:sub(i - 1, i - 1):match("[%w_.]") then
          out[#out + 1] = { i, i + #num - 1, tostring(tonumber(num) + 1), num .. " → n+1" }
        end
        i = i + #num
      elseif SWAP[two] then
        out[#out + 1] = { i, i + 1, SWAP[two], two .. " → " .. SWAP[two] }
        i = i + 2
      elseif (c == "<" or c == ">") and two ~= "<<" and two ~= ">>" then
        out[#out + 1] = { i, i, SWAP[c], c .. " → " .. SWAP[c] }
        i = i + 1
      elseif c == "#" then
        out[#out + 1] = { i, i, "1+#", "#x → 1+#x" }
        i = i + 1
      elseif ARITH[c] and two ~= ".." and prev_is_operand() then
        out[#out + 1] = { i, i, ARITH[c], c .. " → " .. ARITH[c] }
        i = i + 1
      else
        i = i + 1
      end
    end
  end
  return out, nil
end

-- Удалённый оператор: строка — вызов или присваивание (не `local`, не начало блока), скобки
-- закрыты в ней же. Ответ — место { начало, конец, замена, что } или nil.
local KEYWORDS = {
  ["local"] = true,
  ["return"] = true,
  ["if"] = true,
  ["for"] = true,
  ["while"] = true,
  ["end"] = true,
  ["else"] = true,
  ["elseif"] = true,
  ["until"] = true,
  ["repeat"] = true,
  ["do"] = true,
  ["function"] = true,
  ["goto"] = true,
  ["break"] = true,
}
local function statement(line)
  local indent = #line:match("^%s*")
  local body = vim.trim(line)
  local first = body:match("^[%a_][%w_]*")
  if not first or KEYWORDS[first] or body:find("%f[%w_]function%f[^%w_]") then
    return nil
  end
  local bare = body:gsub('"[^"]*"', '""'):gsub("'[^']*'", "''"):gsub("%-%-.*$", "")
  for _, pair in ipairs({ { "%(", "%)" }, { "{", "}" }, { "%[", "%]" } }) do
    local _, open = bare:gsub(pair[1], "")
    local _, close = bare:gsub(pair[2], "")
    if open ~= close then
      return nil
    end
  end
  local call = bare:match("^[%w_%.:%[%]\"']+%b()$") ~= nil
  local assign = bare:match("^[%w_%.%[%]\"', ]+=[^=]") ~= nil
  if call or assign then
    return { indent + 1, #line, "", "оператор удалён" }
  end
end

-- Ключ мутанта: файл:номер строки | строка без отступа | столбец | что. Номер строки различает
-- одинаковые строки (находка Н7: без него они делили одну запись эквивалентного).
local function key(file, ln, line, s)
  local indent = #line:match("^%s*")
  return ("%s:%d|%s|%d|%s"):format(file, ln, vim.trim(line), s[1] - indent, s[4])
end

local mutants = {}
for _, f in ipairs(files) do
  local rel = f:sub(#root + 2)
  local long
  for ln, line in ipairs(vim.fn.readfile(f)) do
    local found
    local inside = long
    found, long = sites(line, long)
    local st = not inside and statement(line)
    if st then
      found[#found + 1] = st
    end
    for _, s in ipairs(found) do
      mutants[#mutants + 1] =
        { file = rel, ln = ln, line = line, site = s, key = key(rel, ln, line, s) }
    end
  end
end

-- Список эквивалентных: строки «ключ # почему поведение не меняется # подтвердил: <гейт>» (ключ — как
-- печатает bin/exam mutants list; подтверждение пишет оркестратор на гейте execute).
local equivalent, stale = {}, {}
if vim.fn.filereadable(root .. "/" .. EQUIVALENT) == 1 then
  for _, l in ipairs(vim.fn.readfile(root .. "/" .. EQUIVALENT)) do
    if l:match("%S") and not l:match("^%s*;") then
      local k, why, who = l:match("^(.-)%s+#%s+(.-)%s+#%s+подтвердил:%s*(.-)%s*$")
      if not k then
        k, why = l:match("^(.-)%s+#%s+(.+)$")
        if k and vim.trim(why) ~= "" then
          print(
            "Э7: эквивалентный мутант ждёт подтверждения оркестратора на гейте execute: "
              .. l
          )
        else
          print("Э7: в " .. EQUIVALENT .. " запись без обоснования: " .. l)
        end
        os.exit(1)
      end
      if vim.trim(why) == "" or vim.trim(who) == "" then
        print(
          "Э7: в "
            .. EQUIVALENT
            .. " запись без обоснования или без подтверждения: "
            .. l
        )
        os.exit(1)
      end
      equivalent[k] = why
      stale[k] = true
    end
  end
end
for _, m in ipairs(mutants) do
  stale[m.key] = nil
end
if next(stale) then
  for k in pairs(stale) do
    print("Э7: эквивалентного мутанта больше нет в коде: " .. k)
  end
  os.exit(1)
end

local want = os.getenv("MD_CALLOUTS_MUTANTS") or "all"
if want == "list" then
  for _, m in ipairs(mutants) do
    print(("%s:%d  %s"):format(m.file, m.ln, m.key))
  end
  print(("Э7: мутантов %d"):format(#mutants))
  os.exit(0)
end
if want ~= "all" then
  -- выборка без повторов по зерну (любое целое, включая 0): частичная перетасовка Фишера — Йейтса
  local r = require("exam.gen").rng(tonumber(os.getenv("MD_CALLOUTS_MUTANTS_SEED") or "1"))
  local n = math.min(tonumber(want), #mutants)
  for i = 1, n do
    local j = i + r.int(#mutants - i + 1) - 1
    mutants[i], mutants[j] = mutants[j], mutants[i]
  end
  mutants = vim.list_slice(mutants, 1, n)
end
print(("Э7: мутантов к прогону %d"):format(#mutants))

-- Копия дерева: мутанты правят её, рабочее дерево не трогается.
local copy = vim.fn.tempname() .. "-mutants"
vim.fn.mkdir(copy, "p")
for _, d in ipairs({ "lua", "tests", "plugin", "ftplugin" }) do
  if vim.fn.isdirectory(root .. "/" .. d) == 1 then
    vim.system({ "cp", "-r", root .. "/" .. d, copy .. "/" .. d }):wait()
  end
end
vim.uv.fs_symlink(root .. "/.deps", copy .. "/.deps")

-- Быстрый срез: unit- и integration-тесты, e2e без соседей и нагрузки — грамматика, корпус, фаззинг,
-- законы, setup, правки Э3 (правила перерисовки), экран и стенд друга (раскладка иконки).
local suite = vim.fn.globpath(copy .. "/tests/unit", "**/test_*.lua", true, true)
vim.list_extend(suite, vim.fn.globpath(copy .. "/tests/integration", "**/test_*.lua", true, true))
for _, f in ipairs({
  "tests/exam/test_fixtures.lua",
  "tests/e2e/test_callout_grammar.lua",
  "tests/e2e/test_spec_corpus.lua",
  "tests/e2e/test_fuzz.lua",
  "tests/e2e/test_laws.lua",
  "tests/e2e/test_setup.lua",
  "tests/e2e/test_edits.lua",
  "tests/e2e/test_screen.lua",
  "tests/e2e/test_stand.lua",
}) do
  suite[#suite + 1] = copy .. "/" .. f
end
local cmd = {
  root .. "/.deps/bin/nvim",
  "--headless",
  "--noplugin",
  "-i",
  "NONE",
  "-u",
  "tests/init.lua",
  "-c",
  "lua MiniTest.run({ collect = { find_files = function() return "
    .. vim.inspect(suite)
    .. " end } })",
}
local function suite_passes()
  local res = vim
    .system(cmd, {
      cwd = copy,
      text = true,
      timeout = 600000,
      env = { MD_CALLOUTS_SEED = "", MD_CALLOUTS_EXAM = "" },
    })
    :wait()
  return res.code == 0
end

local function finish(code)
  vim.fn.delete(copy, "rf")
  os.exit(code)
end

-- Мутанты имеют смысл только на зелёной базе: красный срез «убьёт» любого мутанта.
if not suite_passes() then
  print(
    "Э7: быстрый срез красный и без мутантов — сначала GREEN"
  )
  finish(1)
end

local survived, equal = {}, 0
for k, m in ipairs(mutants) do
  local path = copy .. "/" .. m.file
  local original = vim.fn.readfile(path)
  local s = m.site
  local mutated = vim.deepcopy(original)
  mutated[m.ln] = m.line:sub(1, s[1] - 1) .. s[3] .. m.line:sub(s[2] + 1)
  vim.fn.writefile(mutated, path)
  local killed = not suite_passes()
  vim.fn.writefile(original, path)
  local where = ("%s:%d  %s"):format(m.file, m.ln, m.key)
  if killed then
    print(("[%d/%d] убит   %s"):format(k, #mutants, where))
  elseif equivalent[m.key] then
    equal = equal + 1
    print(
      ("[%d/%d] эквивалентен  %s — %s"):format(k, #mutants, where, equivalent[m.key])
    )
  else
    survived[#survived + 1] = where
    print(("[%d/%d] ВЫЖИЛ  %s"):format(k, #mutants, where))
  end
end
print(
  ("Э7: мутантов %d, эквивалентных %d, выжило %d"):format(
    #mutants,
    equal,
    #survived
  )
)
finish(#survived == 0 and 0 or 1)
