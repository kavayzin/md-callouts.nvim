-- Документ нагрузки Э6 и критерия 5: живой markdown из неповторяющихся блоков — у каждого блока свой
-- номер в каждой строке, поэтому кэш по тексту строки не выигрывает (частично закрытая находка 6
-- вердикта 7811418625). Каждые 50 блоков — длинный список на 200 пунктов и вложенность в 12 уровней.
-- В блоке — всё, на чём упрощённый разбор расходится с эталоном (находка Э-5 вердикта 7813791596):
-- выноска с продолжением и ленивой строкой, слова длиннее символа (`!x`, `!!!`), код отступом, блок
-- HTML, табы в зазоре, после символа и в цитате.
-- Правки и забор нагрузки — здесь же: фикстура (bin/exam fixtures) и тест (tests/e2e/test_load.lua)
-- считают их одинаково, а ответ эталона на каждое состояние хранит фикстура отпечатком проекции.
local M = {}

M.SIZES = { 10000, 100000 }

local BLOCK = {
  "## Раздел %d",
  "",
  "Абзац текста %d с *выделением*, `кодом` и [ссылкой](https://example.org).",
  "",
  "- ! важная выноска %d",
  "- обычный пункт %d",
  "  - ? вложенная выноска %d",
  "  - вложенный пункт %d",
  "- !! составной символ %d",
  "- \\+ символ с косой %d",
  "",
  "```lua",
  "- ! не выноска в коде %d",
  "```",
  "",
  "> - & выноска в цитате %d",
  "",
  "1. первый %d",
  "2. $ выноска с номером %d",
  "",
  "Ещё абзац %d.",
  "",
  "- ! выноска с продолжением %d",
  "  продолжение выноски %d",
  "ленивое продолжение %d",
  "",
  "- !x не выноска %d",
  "- !!! не выноска %d",
  "",
  "Абзац перед кодом отступом %d.",
  "",
  "    - ! код отступом %d",
  "",
  "<div>",
  "- ! в блоке HTML %d",
  "</div>",
  "",
  "-\t?\tтабы в зазоре и после символа %d",
  ">\t- &\tтаб в цитате %d",
  "",
}
-- строки блока (с 0): «- ! важная выноска», «- обычный пункт»
M.CALLOUT, M.PLAIN_ITEM = 4, 5

local function long_list(k)
  local out = {}
  for i = 1, 200 do
    out[i] = i % 5 == 0 and ("- @ выноска %d.%d"):format(k, i)
      or ("- пункт %d.%d"):format(k, i)
  end
  out[#out + 1] = ""
  return out
end

local function deep(k)
  local out = {}
  for d = 0, 11 do
    out[#out + 1] = string.rep("  ", d)
      .. (d % 2 == 0 and "- ~ уровень " or "- уровень ")
      .. k
      .. "."
      .. d
  end
  out[#out + 1] = ""
  return out
end

-- Документ на n строк и строки начала блоков (с 0).
function M.document(n)
  local lines, starts, k = {}, {}, 0
  while #lines < n do
    k = k + 1
    starts[#starts + 1] = #lines
    for _, l in ipairs(BLOCK) do
      lines[#lines + 1] = l:find("%d", 1, true) and l:format(k) or l
    end
    if k % 50 == 0 then
      vim.list_extend(lines, long_list(k))
      vim.list_extend(lines, deep(k))
    end
  end
  return lines, starts
end

-- Строки выносок «- ! важная выноска» первого, среднего и последнего блока.
function M.ready_rows(starts)
  return {
    starts[1] + M.CALLOUT,
    starts[math.floor(#starts / 2)] + M.CALLOUT,
    starts[#starts] + M.CALLOUT,
  }
end

-- Правки строки: «- ! » вместо «- » в обычном пункте десяти блоков по документу (первая — прогрев).
function M.edit_rows(starts)
  local rows = {}
  for k = 0, 9 do
    rows[#rows + 1] = starts[math.max(1, math.floor(#starts * k / 10))] + M.PLAIN_ITEM
  end
  return rows
end

-- Забор: незакрытый ~~~ в начале блока сразу после средней выноски; выше — средняя выноска, ниже —
-- последняя.
function M.fence(starts)
  return {
    at = starts[math.floor(#starts / 2) + 1],
    up = starts[math.floor(#starts / 2)] + M.CALLOUT,
    down = starts[#starts] + M.CALLOUT,
  }
end
M.FENCE = "~~~~~~~~~~"

-- Состояния документа n строк, которые сверяет тест: открытие, после десяти правок, с забором.
function M.states(n)
  local lines, starts = M.document(n)
  local open = vim.deepcopy(lines)
  for _, row in ipairs(M.edit_rows(starts)) do
    lines[row + 1] = lines[row + 1]:sub(1, 2) .. "! " .. lines[row + 1]:sub(3)
  end
  local edited = vim.deepcopy(lines)
  local f = M.fence(starts)
  table.insert(lines, f.at + 1, M.FENCE)
  return { open = open, edited = edited, fence = lines }
end

-- Отпечаток проекции (tests/exam/probe.lua): одна строка на метку, по порядку.
function M.digest(projection)
  return { count = #projection, sha = vim.fn.sha256(table.concat(projection, "\n")) }
end

return M
