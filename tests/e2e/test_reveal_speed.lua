-- #4, критерий 3. Скорость снятия иконки на буфере в 10 000 строк.
--   проход: курсор проходит весь буфер по строке (j до конца, k до начала); шаг — то, что главный
--     цикл Neovim делает на клавишу движения: движение, CursorMoved, перерисовка;
--   клавиши: настоящий ввод (nvim_input) — вход во вставку и замену и выход из них, j, k, <C-d>, <C-u>,
--     G, gg; время клавиши — от её обработки (vim.on_key) до конца последней перерисовки за ней
--     (on_end decoration provider замера).
-- Бюджет кадра #2 — 16 мс: 99-й перцентиль и шага, и клавиши с плагином укладывается в него, а к
-- среднему шагу прохода без плагина плагин добавляет не больше 1 мс.
-- Документ — блок живого markdown из test_load.lua, каждая десятая строка — выноска.
local MiniTest = require("mini.test")
local child = require("exam.child").new()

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

local N, FRAME, EXTRA = 10000, 16, 1

local OPEN = [[
  local n, block, plugin = ...
  local lines = {}
  while #lines < n do vim.list_extend(lines, block) end
  local path = vim.fn.tempname() .. ".md"
  vim.fn.writefile(lines, path)
  if plugin then require("md_callouts").setup() end
  vim.cmd("silent edit " .. path)
  vim.cmd("redraw")
]]

local function stats(list)
  local sum = 0
  for _, s in ipairs(list) do
    sum = sum + s
  end
  table.sort(list)
  return { n = #list, mean = sum / #list, p99 = list[math.ceil(#list * 0.99)], max = list[#list] }
end

local PASS = [[
  local n = ...
  local function ms(t) return (vim.uv.hrtime() - t) / 1e6 end
  local steps = {}
  local function move(keys)
    local t = vim.uv.hrtime()
    vim.cmd("normal! " .. keys)
    vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
    vim.cmd("redraw")
    steps[#steps + 1] = ms(t)
  end
  vim.cmd("normal! gg")
  for _ = 1, n - 1 do move("j") end
  for _ = 1, n - 1 do move("k") end
  return steps
]]

-- Замер клавиш: время обработки каждой клавиши и конца каждой перерисовки.
local PROBE = [[
  _G.frames = { keys = {}, ends = {} }
  vim.on_key(function()
    table.insert(_G.frames.keys, vim.uv.hrtime())
  end, vim.api.nvim_create_namespace("exam_keys"))
  vim.api.nvim_set_decoration_provider(vim.api.nvim_create_namespace("exam_frames"), {
    on_end = function()
      table.insert(_G.frames.ends, vim.uv.hrtime())
    end,
  })
]]

local KEYS_RESULT = [[
  local f, out = _G.frames, {}
  local e = 1
  for i, t in ipairs(f.keys) do
    local stop = f.keys[i + 1] or math.huge
    local last
    while f.ends[e] and f.ends[e] < stop do
      if f.ends[e] >= t then last = f.ends[e] end
      e = e + 1
    end
    if last then out[#out + 1] = (last - t) / 1e6 end
  end
  return out
]]

local SEQ = {}
for i = 1, 40 do
  vim.list_extend(
    SEQ,
    { "i", "<Esc>", "j", "R", "<Esc>", "k", "<C-d>", i % 2 == 0 and "G" or "gg", "<C-u>", "j" }
  )
end

local function measure(plugin)
  child.boot(50, 120)
  child.lua(OPEN, { N, BLOCK, plugin })
  local pass = stats(child.lua(PASS, { N }))
  child.lua(PROBE)
  for _, k in ipairs(SEQ) do
    child.type_keys(k)
  end
  child.lua("vim.cmd('redraw')")
  local keys = stats(child.lua(KEYS_RESULT))
  return pass, keys
end

T[("%d строк: шаг и клавиша — p99 ≤ %d мс, плагин добавляет к среднему шагу ≤ %d мс"):format(
  N,
  FRAME,
  EXTRA
)] = function()
  local plain, plain_keys = measure(false)
  local pass, keys = measure(true)
  local msg = (
    "проход %d шагов: среднее %.3f мс (без плагина %.3f), p99 %.3f, макс %.3f; "
    .. "клавиши %d: среднее %.3f мс (без плагина %.3f), p99 %.3f, макс %.3f"
  ):format(
    pass.n,
    pass.mean,
    plain.mean,
    pass.p99,
    pass.max,
    keys.n,
    keys.mean,
    plain_keys.mean,
    keys.p99,
    keys.max
  )
  if pass.p99 > FRAME or keys.p99 > FRAME or pass.mean - plain.mean > EXTRA then
    error("бюджет превышен: " .. msg, 0)
  end
  MiniTest.add_note(msg)
end

return T
