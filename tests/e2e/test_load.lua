-- Критерий 5 и Э6. Скорость: открытие документа и правка строки укладываются в бюджет research.
-- Документ — повторённый блок живого markdown (заголовок, абзац, пункты и выноски, вложенность,
-- код, цитата, нумерованный список), каждая десятая строка — выноска.
--   открытие: прирост времени :edit с плагином против :edit того же файла без него;
--   правка строки: от правки до иконки в этой строке (медиана 9 правок);
--   забор: незакрытый забор ~~~ в первой строке и его удаление — до пересчёта последнего блока.
-- Бюджеты — 2-кратный запас к замерам research на Xeon 2.3 ГГц (см. сдачу #2). Быстрый срез —
-- 10 000 строк (критерий 5), полный (bin/exam) — ещё 100 000 строк (Э6).
local MiniTest = require("mini.test")
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

local BLOCK = {
  "## Раздел",
  "",
  "Абзац текста с *выделением*, `кодом` и [ссылкой](https://example.org).",
  "",
  "- ! важная выноска",
  "- обычный пункт",
  "  - ? вложенная выноска",
  "  - вложенный пункт",
  "",
  "```lua",
  "- ! не выноска в коде",
  "```",
  "",
  "> - & выноска в цитате",
  "",
  "1. первый",
  "2. $ выноска с номером",
  "",
  "Ещё абзац.",
  "",
}

local BUDGET = {
  [10000] = { open = 100, edit = 16, fence = 100 },
  [100000] = { open = 500, edit = 16, fence = 500 },
}

local MEASURE = [[
  local n, block = ...
  local lines = {}
  while #lines < n do vim.list_extend(lines, block) end
  local path_a, path_b = vim.fn.tempname() .. ".md", vim.fn.tempname() .. ".md"
  vim.fn.writefile(lines, path_a)
  vim.fn.writefile(lines, path_b)
  local function ms(t) return (vim.uv.hrtime() - t) / 1e6 end
  local function icon_at(row)
    local id = vim.api.nvim_get_namespaces().md_callouts
    if not id then return false end
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, id, { row, 0 }, { row, -1 }, { details = true })) do
      if m[4].virt_text then return true end
    end
    return false
  end
  local function until_(pred)
    if not vim.wait(5000, pred, 1) then error("раскраска не сошлась за 5 с") end
  end
  local blocks = #lines / #block
  local last = (blocks - 1) * #block + 4 -- «- ! важная выноска» последнего блока (с 0)

  local t = vim.uv.hrtime()
  vim.cmd("silent edit " .. path_a)
  local plain = ms(t)
  vim.cmd("bwipe!")

  require("md_callouts").setup()
  t = vim.uv.hrtime()
  vim.cmd("silent edit " .. path_b)
  until_(function() return icon_at(last) end)
  local open = ms(t) - plain

  local edits = {}
  for k = 1, 9 do
    local row = math.floor(blocks * k / 10) * #block + 5 -- «- обычный пункт» k-го десятка блоков
    t = vim.uv.hrtime()
    vim.api.nvim_buf_set_text(0, row, 2, row, 2, { "! " })
    until_(function() return icon_at(row) end)
    edits[k] = ms(t)
  end
  table.sort(edits)

  t = vim.uv.hrtime()
  -- тильды: блоки документа огорожены ```, так что этот забор не закроется до конца документа
  vim.api.nvim_buf_set_lines(0, 0, 0, false, { "~~~~~~~~~~" })
  until_(function() return not icon_at(last + 1) end)
  local fence_on = ms(t)
  t = vim.uv.hrtime()
  vim.api.nvim_buf_set_lines(0, 0, 1, false, {})
  until_(function() return icon_at(last) end)
  local fence_off = ms(t)
  vim.cmd("bwipe!")
  return { open = open, plain = plain, edit = edits[5], fence = math.max(fence_on, fence_off) }
]]

local sizes = exam.full and { 10000, 100000 } or { 10000 }
for _, n in ipairs(sizes) do
  local b = BUDGET[n]
  T[("%d строк: открытие ≤ %d мс сверх Neovim, правка строки ≤ %d мс, забор ≤ %d мс"):format(
    n,
    b.open,
    b.edit,
    b.fence
  )] = function()
    child.boot()
    local got = child.lua(MEASURE, { n, BLOCK })
    local msg = ("%d строк: открытие +%.1f мс (без плагина %.1f), правка %.1f мс, забор %.1f мс"):format(
      n,
      got.open,
      got.plain,
      got.edit,
      got.fence
    )
    if got.open > b.open or got.edit > b.edit or got.fence > b.fence then
      error("бюджет превышен: " .. msg, 0)
    end
  end
end

return T
