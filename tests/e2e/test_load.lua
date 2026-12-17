-- Критерий 5 и Э6. Скорость: открытие документа, правка строки и забор укладываются в бюджет research.
-- Документ — живой markdown: блоки (заголовок, абзац, пункты и выноски, вложенность, код, цитата,
-- нумерованный список), длинный список на 200 пунктов и вложенность в 12 уровней.
-- Замер честный: два дочерних Neovim — без плагина и с ним — по очереди (одна машина, один шум),
-- первый замер каждого — прогрев и отбрасывается, ответ — медиана.
--   открытие: :edit с плагином до готовой раскраски первой, средней и последней выноски (иконка и
--             цвет в байтах) против :edit того же файла в Neovim без плагина;
--   правка строки: от правки до иконки и цвета этой строки (медиана 9 правок);
--   забор: незакрытый ~~~ в середине документа — до того, как выноски ниже погасли, а выше целы;
--          и его удаление — до того, как выноски ниже вернулись (медиана 3 раз, большее из двух).
-- Бюджеты — 2-кратный запас к оценке research на Xeon 2.3 ГГц (см. сдачу #2). Быстрый срез —
-- 10 000 строк (критерий 5), полный (bin/exam) — ещё 100 000 строк (Э6).
local MiniTest = require("mini.test")
local exam = require("exam.child")
local plain, ours = exam.new(), exam.new()

local T = MiniTest.new_set({
  hooks = {
    post_once = function()
      plain.stop()
      ours.stop()
    end,
  },
})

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
local CALLOUT, PLAIN_ITEM = 4, 5 -- строки блока (с 0): «- ! важная выноска», «- обычный пункт»

local function long_list()
  local out = {}
  for i = 1, 200 do
    out[i] = i % 5 == 0 and ("- @ выноска %d"):format(i) or ("- пункт %d"):format(i)
  end
  out[#out + 1] = ""
  return out
end

local function deep()
  local out = {}
  for d = 0, 11 do
    out[#out + 1] = string.rep("  ", d)
      .. (d % 2 == 0 and "- ~ уровень " or "- уровень ")
      .. d
  end
  out[#out + 1] = ""
  return out
end

-- Документ на n строк и строки начала блоков (с 0).
local function document(n)
  local lines, starts, k = {}, {}, 0
  while #lines < n do
    k = k + 1
    starts[#starts + 1] = #lines
    vim.list_extend(lines, BLOCK)
    if k % 50 == 0 then
      vim.list_extend(lines, long_list())
      vim.list_extend(lines, deep())
    end
  end
  return lines, starts
end

local BUDGET = {
  [10000] = { open = 100, edit = 16, fence = 100 },
  [100000] = { open = 500, edit = 16, fence = 500 },
}

-- В дочернем Neovim: открыть файл и ждать готовности (с плагином) — время, мс.
local OPEN = [[
  local path, ready = ...
  local probe = require("exam.probe")
  pcall(vim.cmd, "silent! bwipeout!")
  local t = vim.uv.hrtime()
  vim.cmd("silent edit " .. path)
  if ready then
    local ok = vim.wait(5000, function()
      for _, w in ipairs(ready) do
        if not probe.same(probe.projection(0, w[1], w[1]), w[2]) then return false end
      end
      return true
    end, 1)
    if not ok then error("раскраска при открытии не сошлась за 5 с", 0) end
  end
  return (vim.uv.hrtime() - t) / 1e6
]]

-- Ожидаемая проекция строки r с выноской «- ! …» в одну строку.
local function callout_row(r, line)
  return { r, { ("C:%d:2:%d:!"):format(r, #line), ("I:%d:2:!"):format(r) } }
end

local function median(t)
  table.sort(t)
  return t[math.floor((#t + 1) / 2)]
end

local function measure(n)
  local lines, starts = document(n)
  local path = vim.fn.tempname() .. ".md"
  vim.fn.writefile(lines, path)
  local function row_of(block, off)
    return starts[block] + off
  end
  local first, mid, last =
    row_of(1, CALLOUT), row_of(math.floor(#starts / 2), CALLOUT), row_of(#starts, CALLOUT)
  local ready = {
    callout_row(first, BLOCK[CALLOUT + 1]),
    callout_row(mid, BLOCK[CALLOUT + 1]),
    callout_row(last, BLOCK[CALLOUT + 1]),
  }

  plain.boot()
  ours.boot()
  ours.setup()
  local p, o = {}, {}
  for i = 1, 6 do
    p[i] = plain.lua(OPEN, { path })
    o[i] = ours.lua(OPEN, { path, ready })
  end
  local plain_ms = median(vim.list_slice(p, 2))
  local open_ms = median(vim.list_slice(o, 2)) - plain_ms

  local edit_ms = ours.lua(
    [[
    local rows, line = ...
    local probe = require("exam.probe")
    local out = {}
    for k, row in ipairs(rows) do
      local want = { ("C:%d:2:%d:!"):format(row, #line + 2), ("I:%d:2:!"):format(row) }
      local t = vim.uv.hrtime()
      vim.api.nvim_buf_set_text(0, row, 2, row, 2, { "! " })
      if not vim.wait(5000, function() return probe.same(probe.projection(0, row, row), want) end, 1) then
        error("правка строки не раскрашена за 5 с", 0)
      end
      out[k] = (vim.uv.hrtime() - t) / 1e6
    end
    return out
  ]],
    {
      (function()
        local rows = {}
        for k = 0, 9 do -- первая правка — прогрев
          rows[#rows + 1] = row_of(math.max(1, math.floor(#starts * k / 10)), PLAIN_ITEM)
        end
        return rows
      end)(),
      BLOCK[PLAIN_ITEM + 1],
    }
  )
  local edit = median(vim.list_slice(edit_ms, 2))

  local at = starts[math.floor(#starts / 2) + 1] -- начало блока сразу после средней выноски
  local fence = ours.lua(
    [[
    local at, up, down, line = ...
    local probe = require("exam.probe")
    local function is(row, want) return probe.same(probe.projection(0, row, row), want) end
    local up_want = { ("C:%d:2:%d:!"):format(up, #line), ("I:%d:2:!"):format(up) }
    local function until_(what, pred)
      if not vim.wait(5000, pred, 1) then error("забор: " .. what .. " — не сошлось за 5 с", 0) end
    end
    local out = {}
    for i = 1, 4 do -- первый раз — прогрев
      local t = vim.uv.hrtime()
      vim.api.nvim_buf_set_lines(0, at, at, false, { "~~~~~~~~~~" })
      until_("ниже погасли, выше целы", function() return is(down + 1, {}) and is(up, up_want) end)
      local on = (vim.uv.hrtime() - t) / 1e6
      local down_want = { ("C:%d:2:%d:!"):format(down, #line), ("I:%d:2:!"):format(down) }
      t = vim.uv.hrtime()
      vim.api.nvim_buf_set_lines(0, at, at + 1, false, {})
      until_("ниже вернулись", function() return is(down, down_want) and is(up, up_want) end)
      out[i] = math.max(on, (vim.uv.hrtime() - t) / 1e6)
    end
    return out
  ]],
    { at, mid, last, BLOCK[CALLOUT + 1] }
  )
  os.remove(path)
  return { plain = plain_ms, open = open_ms, edit = edit, fence = median(vim.list_slice(fence, 2)) }
end

local sizes = exam.full and { 10000, 100000 } or { 10000 }
for _, n in ipairs(sizes) do
  local b = BUDGET[n]
  T[("%d строк: открытие ≤ %d мс сверх Neovim, правка строки ≤ %d мс, забор ≤ %d мс"):format(
    n,
    b.open,
    b.edit,
    b.fence
  )] = function()
    local got = measure(n)
    local msg = ("%d строк: открытие +%.1f мс (без плагина %.1f), правка %.1f мс, забор %.1f мс (медианы)"):format(
      n,
      got.open,
      got.plain,
      got.edit,
      got.fence
    )
    if got.open > b.open or got.edit > b.edit or got.fence > b.fence then
      error("бюджет превышен: " .. msg, 0)
    end
    MiniTest.add_note(msg)
  end
end

return T
