-- Э7. Мутанты: каждое правило домена обязано уронить хотя бы один тест быстрого среза.
-- Мутант — одна правка одного места кода в lua/md_callouts/domain: сравнение (== ~= < <= > >=),
-- связка (and/or), отрицание (not), истина (true/false), целое число (n → n + 1). Строки и
-- комментарии не трогаются. Мутант выжил — тестов на это правило нет: экзамен не сдан.
-- Запуск: bin/exam mutants [N] — N мутантов по зерну MD_CALLOUTS_SEED (без N — все).
local root = vim.fn.getcwd()
local domain = root .. "/lua/md_callouts/domain"
local files = vim.fn.globpath(domain, "**/*.lua", true, true)
table.sort(files)
if #files == 0 then
  print("Э7: в lua/md_callouts/domain нет кода — мутировать нечего")
  os.exit(1)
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

-- Места мутаций строки: { начало, конец, замена } вне строк и комментария.
local function sites(line)
  local out, i, n = {}, 1, #line
  while i <= n do
    local c = line:sub(i, i)
    if line:sub(i, i + 1) == "--" then
      break
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= n and line:sub(j, j) ~= c do
        j = j + (line:sub(j, j) == "\\" and 2 or 1)
      end
      i = j + 1
    elseif line:sub(i, i + 1) == "[[" then
      break
    else
      local two = line:sub(i, i + 1)
      local word = line:match("^[%a_][%w_]*", i)
      local num = line:match("^%d+", i)
      if SWAP[two] and two ~= "--" then
        out[#out + 1] = { i, i + 1, SWAP[two] }
        i = i + 2
      elseif (c == "<" or c == ">") and two ~= "<<" then
        out[#out + 1] = { i, i, SWAP[c] }
        i = i + 1
      elseif word then
        if SWAP[word] and line:sub(i - 1, i - 1):match("[%w_.]") == nil then
          out[#out + 1] = { i, i + #word - 1, SWAP[word] }
        end
        i = i + #word
      elseif num and line:sub(i - 1, i - 1):match("[%w_.]") == nil then
        out[#out + 1] = { i, i + #num - 1, tostring(tonumber(num) + 1) }
        i = i + #num
      else
        i = i + 1
      end
    end
  end
  return out
end

local mutants = {}
for _, f in ipairs(files) do
  local lines = vim.fn.readfile(f)
  for ln, line in ipairs(lines) do
    if not line:match("^%s*%-%-") then
      for _, s in ipairs(sites(line)) do
        mutants[#mutants + 1] = { file = f, ln = ln, site = s }
      end
    end
  end
end

local want = os.getenv("MD_CALLOUTS_MUTANTS") or "all"
if want ~= "all" then
  local n, seed = tonumber(want), tonumber(os.getenv("MD_CALLOUTS_SEED") or "1")
  local pick = {}
  local x = seed
  while #pick < math.min(n, #mutants) do
    x = (x * 16807) % 2147483647
    local i = x % #mutants + 1
    if mutants[i] then
      pick[#pick + 1] = mutants[i]
      mutants[i] = false
    end
  end
  mutants = pick
end

-- Быстрый срез законов и примеров: тот же, что в bin/check, без экрана и нагрузки.
local FAST = "tests/e2e/test_callout_grammar.lua', 'tests/e2e/test_spec_corpus.lua', "
  .. "'tests/e2e/test_fuzz.lua', 'tests/e2e/test_laws.lua', 'tests/e2e/test_setup.lua"
local cmd = {
  root .. "/.deps/bin/nvim",
  "--headless",
  "--noplugin",
  "-i",
  "NONE",
  "-u",
  "tests/init.lua",
  "-c",
  "lua MiniTest.run({ collect = { find_files = function() return { '" .. FAST .. "' } end } })",
}

-- Мутанты имеют смысл только на зелёной базе: красный срез «убьёт» любого мутанта.
local base = vim.system(cmd, { cwd = root, text = true, timeout = 600000 }):wait()
if base.code ~= 0 then
  print(
    "Э7: быстрый срез красный и без мутантов — сначала GREEN"
  )
  os.exit(1)
end

local survived = {}
for k, m in ipairs(mutants) do
  local original = vim.fn.readfile(m.file)
  local line = original[m.ln]
  local s = m.site
  local mutated = vim.deepcopy(original)
  mutated[m.ln] = line:sub(1, s[1] - 1) .. s[3] .. line:sub(s[2] + 1)
  vim.fn.writefile(mutated, m.file)
  local ok, res = pcall(function()
    return vim.system(cmd, { cwd = root, text = true, timeout = 600000 }):wait()
  end)
  vim.fn.writefile(original, m.file)
  local where = ("%s:%d  %s → %s"):format(m.file:sub(#root + 2), m.ln, line:sub(s[1], s[2]), s[3])
  if ok and res.code == 0 then
    survived[#survived + 1] = where
    print(("[%d/%d] ВЫЖИЛ  %s"):format(k, #mutants, where))
  else
    print(("[%d/%d] убит   %s"):format(k, #mutants, where))
  end
end
print(("Э7: мутантов %d, выжило %d"):format(#mutants, #survived))
os.exit(#survived == 0 and 0 or 1)
