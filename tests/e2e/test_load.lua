-- Критерий 5 и Э6. Скорость: открытие документа, правка строки и забор укладываются в бюджет research,
-- и раскраска при этом верна целиком. Документ — живой markdown из неповторяющихся блоков
-- (tests/exam/load.lua): заголовок, абзац, выноски простые, составные и с косой, вложенность, код,
-- цитата, нумерованный список; длинный список на 200 пунктов и вложенность в 12 уровней.
-- Замер честный: два дочерних Neovim — без плагина и с ним — по очереди (одна машина, один шум),
-- первый замер каждого — прогрев и отбрасывается, ответ — медиана.
--   открытие: :edit с плагином против :edit того же файла в Neovim без плагина; раскраска с нуля
--             синхронна (К1): сразу после :edit вся проекция равна ответу эталона;
--   правка строки: от правки до якоря и цвета этой строки (медиана 9 правок); через SETTLE_MS — вся
--             проекция равна ответу эталона;
--   забор: незакрытый ~~~ в середине документа — до того, как выноска ниже погасла, а выше цела;
--          и его удаление — до того, как выноска ниже вернулась (медиана 3 раз, большее из двух);
--          с забором и после его удаления — вся проекция равна ответу эталона.
-- Ответ эталона на каждое состояние — отпечаток проекции в tests/fixtures/load_callouts.json
-- (bin/exam fixtures). Упрощённый путь для больших файлов эти сверки не проходит (находка Н6).
-- Бюджеты — 2-кратный запас к оценке research на Xeon 2.3 ГГц. Быстрый срез — 10 000 строк
-- (критерий 5), полный (bin/exam) — ещё 100 000 строк (Э6).
local MiniTest = require("mini.test")
local exam = require("exam.child")
local load = require("exam.load")
local corpus = require("exam.corpus")
local probe = require("exam.probe")
local plain, ours = exam.new(), exam.new()

local T = MiniTest.new_set({
  hooks = {
    post_case = function()
      ours.assert_clean()
    end,
    post_once = function()
      plain.stop()
      ours.stop()
    end,
  },
})

local fixture = corpus.load(corpus.load_fixture)

local BUDGET = {
  [10000] = { open = 100, edit = 16, fence = 100 },
  [100000] = { open = 500, edit = 16, fence = 500 },
}

-- В дочернем Neovim: открыть файл — время :edit, мс.
local OPEN = [[
  local path = ...
  vim.cmd("silent bwipeout!")
  local t = vim.uv.hrtime()
  vim.cmd("silent edit " .. path)
  return (vim.uv.hrtime() - t) / 1e6
]]

-- Отпечаток всей проекции текущего буфера.
local DIGEST = [[
  return require("exam.load").digest(require("exam.probe").projection(0))
]]

-- Ожидаемая проекция строки r с выноской «- ! …» в одну строку (маркер в байте 0, символ в 2).
local function callout_row(r, len)
  return { ("C:%d:0:%d:!"):format(r, len), ("S:%d:2:3"):format(r) }
end

local function median(t)
  table.sort(t)
  return t[math.floor((#t + 1) / 2)]
end

local function whole(n, state, what)
  local want = fixture[tostring(n)][state].projection
  local got = ours.lua(DIGEST)
  if got.sha ~= want.sha then
    error(
      ("%d строк, %s: раскраска документа не равна ответу эталона (меток %d, эталон %d)"):format(
        n,
        what,
        got.count,
        want.count
      ),
      0
    )
  end
end

local function measure(n)
  local lines, starts = load.document(n)
  local path = vim.fn.tempname() .. ".md"
  vim.fn.writefile(lines, path)

  plain.boot()
  ours.boot()
  ours.setup()
  local p, o = {}, {}
  for i = 1, 6 do
    p[i] = plain.lua(OPEN, { path })
    o[i] = ours.lua(OPEN, { path })
  end
  local plain_ms = median(vim.list_slice(p, 2))
  local open_ms = median(vim.list_slice(o, 2)) - plain_ms
  -- К1: раскраска с нуля готова к возврату из :edit — вся, а не три строки
  whole(n, "open", "сразу после :edit")

  local edit_ms = ours.lua(
    [[
    local rows = ...
    local probe = require("exam.probe")
    local out = {}
    for k, row in ipairs(rows) do
      local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]
      local want = { ("C:%d:0:%d:!"):format(row, #line + 2), ("S:%d:2:3"):format(row) }
      local t = vim.uv.hrtime()
      vim.api.nvim_buf_set_text(0, row, 2, row, 2, { "! " })
      if not vim.wait(5000, function() return probe.same(probe.projection(0, row, row), want) end, 1) then
        error("правка строки не раскрашена за 5 с", 0)
      end
      out[k] = (vim.uv.hrtime() - t) / 1e6
    end
    return out
  ]],
    { load.edit_rows(starts) }
  )
  local edit = median(vim.list_slice(edit_ms, 2))
  vim.uv.sleep(probe.SETTLE_MS)
  whole(n, "edited", "после десяти правок")

  local f = load.fence(starts)
  local up_len = #lines[f.up + 1]
  local fence = ours.lua(
    [[
    local f, fence, up_want, down_want = ...
    local probe = require("exam.probe")
    local function is(row, want) return probe.same(probe.projection(0, row, row), want) end
    local function until_(what, pred)
      if not vim.wait(5000, pred, 1) then error("забор: " .. what .. " — не сошлось за 5 с", 0) end
    end
    local out = {}
    for i = 1, 4 do -- первый раз — прогрев
      local t = vim.uv.hrtime()
      vim.api.nvim_buf_set_lines(0, f.at, f.at, false, { fence })
      until_("ниже погасли, выше целы", function() return is(f.down + 1, {}) and is(f.up, up_want) end)
      local on = (vim.uv.hrtime() - t) / 1e6
      t = vim.uv.hrtime()
      vim.api.nvim_buf_set_lines(0, f.at, f.at + 1, false, {})
      until_("ниже вернулись", function() return is(f.down, down_want) and is(f.up, up_want) end)
      out[i] = math.max(on, (vim.uv.hrtime() - t) / 1e6)
    end
    return out
  ]],
    {
      f,
      load.FENCE,
      callout_row(f.up, up_len),
      callout_row(f.down, #lines[f.down + 1]),
    }
  )
  vim.uv.sleep(probe.SETTLE_MS)
  whole(n, "edited", "после снятия забора")
  ours.api.nvim_buf_set_lines(0, f.at, f.at, false, { load.FENCE })
  vim.uv.sleep(probe.SETTLE_MS)
  whole(n, "fence", "с забором в середине")
  os.remove(path)
  return { plain = plain_ms, open = open_ms, edit = edit, fence = median(vim.list_slice(fence, 2)) }
end

local sizes = exam.full and load.SIZES or { load.SIZES[1] }
for _, n in ipairs(sizes) do
  local b = BUDGET[n]
  T[("%d строк: открытие ≤ %d мс сверх Neovim, правка строки ≤ %d мс, забор ≤ %d мс, раскраска верна целиком"):format(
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
