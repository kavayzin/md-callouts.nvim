-- #4, критерий 2. Закон: после любой цепочки движений курсора, смен режима и правок экран окна
-- совпадает с экраном раскраски с нуля — тот же текст открыт в свежем Neovim, курсор в той же строке,
-- тот же режим. Сравниваются знаки ячеек и разбиение ячеек на классы равных атрибутов (номера
-- атрибутов у двух процессов свои). Цепочки — по зерну, зерно и шаг падения печатаются;
-- MD_CALLOUTS_SEED=<зерно> повторяет одну цепочку. Быстрый срез — 1 цепочка по 10 шагов, полный
-- (bin/exam) — 100 по 50 (в них и зерно 4000045: после «o» строки сдвинуты, а пересчёт ещё не прошёл).
-- Без снятия закон пуст (обе стороны рисуют иконки одинаково), поэтому предпосылка — снятие есть:
-- строка курсора с выноской в свежем буфере показывает исходный символ.
local MiniTest = require("mini.test")
local exam = require("exam.child")
local gen = require("exam.gen")
local child, ref = exam.new(), exam.new()

local T = MiniTest.new_set({
  hooks = {
    -- К2: ошибки обоих дочерних Neovim роняют кейс
    post_case = function()
      child.assert_clean()
      ref.assert_clean()
    end,
    post_once = function()
      child.stop()
      ref.stop()
    end,
  },
})

local CHAINS, STEPS = 1, 10
if exam.full then
  CHAINS, STEPS = 100, 50
end

local KINDS = {
  ["!"] = { name = "Bang", icon = "✓" },
  ["?"] = { name = "Ask", icon = "🔥" },
  ["!!"] = { name = "Urgent", icon = "Ж" },
  ["+"] = { name = "Done", icon = "✚" },
}
-- Настройки показа исходного символа (имена — см. шапку test_reveal.lua); nil — умолчание.
local REVEALS = {
  { "умолчание", nil },
  { "без строки курсора", { cursor_line = false } },
  { "режимы { R }", { modes = { "R" } } },
  { "режимов нет", { modes = {} } },
  { "режимы { i, R }", { modes = { "i", "R" } } },
}

local POOL = {
  "- ! купить молоко",
  "- обычный пункт",
  "- ? спросить",
  "  - !! срочно",
  "> - \\+ решено",
  "1.\t! с табом",
  "* ! звезда",
  "- \\! с косой",
  "```",
  "",
  "текст абзаца",
  "- !x не символ",
  "2) ? номер",
  "-\t?\tтабы",
  "- ? 🔥 юникод",
  "   - ? отступ три",
}
local MAX_LINES = 14

local NORMAL =
  { "j", "k", "j", "k", "gg", "G", "w", "b", "$", "0", "3j", "2k", "x", "u", "<C-r>", "J" }
local ENTER = { "i", "a", "A", "I", "R", "o" }
local INSERT = { "!", " ", "x", "\\", "й", "<BS>", "<Left>", "<Right>", "<Up>", "<Down>" }
local LEAVE = { "<Esc>", "<C-c>" }

local GRAB = [[
  local text, attr, ids = {}, {}, {}
  for r = 1, vim.o.lines - 1 do
    local t, a = {}, {}
    for c = 1, vim.o.columns do
      t[c] = vim.fn.screenstring(r, c)
      local id = vim.fn.screenattr(r, c)
      if not ids[id] then
        ids[#ids + 1] = id
        ids[id] = #ids
      end
      a[c] = ids[id]
    end
    text[r], attr[r] = table.concat(t), table.concat(a, ",")
  end
  return { text = text, attr = attr }
]]

local function start(nvim, reveal)
  nvim.boot(24, 60)
  nvim.o.laststatus = 0
  nvim.cmd("silent! NoMatchParen")
  -- разбор tree-sitter синхронный: иначе свежий буфер эталона рисуется до подсветки markdown
  nvim.g._ts_force_sync_parsing = true
  nvim.lua([[require("md_callouts").setup(...)]], { { kinds = KINDS, reveal = reveal } })
end

-- Экран раскраски с нуля: свежий буфер с теми же строками, курсор в той же строке, тот же режим.
local function from_scratch(lines, cursor, mode)
  ref.lua(
    [[
    local lines, cursor = ...
    local old = vim.api.nvim_get_current_buf()
    local b = vim.api.nvim_create_buf(true, true)
    vim.api.nvim_buf_set_lines(b, 0, -1, false, lines)
    vim.api.nvim_win_set_buf(0, b)
    vim.bo[b].filetype = "markdown"
    vim.api.nvim_win_set_cursor(0, { cursor[1], 0 })
    vim.api.nvim_buf_delete(old, { force = true })
  ]],
    { lines, cursor }
  )
  if mode ~= "n" then
    ref.type_keys(mode)
  end
  local g = ref.lua(GRAB)
  if mode ~= "n" then
    ref.type_keys("<Esc>")
  end
  return g
end

local function diff(got, want)
  for r = 1, #want.text do
    if got.text[r] ~= want.text[r] or got.attr[r] ~= want.attr[r] then
      return ("экранная строка %d\n  цепочка: %s\n  с нуля:  %s\n  атрибуты цепочки: %s\n  атрибуты с нуля:  %s"):format(
        r,
        got.text[r],
        want.text[r],
        got.attr[r],
        want.attr[r]
      )
    end
  end
end

local function chain(seed)
  local r = gen.rng(seed)
  local reveal = REVEALS[r.int(#REVEALS)]
  local lines = {}
  for _ = 1, 4 + r.int(8) do
    lines[#lines + 1] = r.pick(POOL)
  end
  start(child, reveal[2])
  start(ref, reveal[2])
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  child.bo.filetype = "markdown"
  local log = {}
  for step = 0, STEPS do
    local mode = child.api.nvim_get_mode().mode
    if step > 0 then
      local keys
      if mode == "n" then
        keys = r.chance(0.3) and r.pick(ENTER) or r.pick(NORMAL)
        if keys == "o" and child.api.nvim_buf_line_count(0) >= MAX_LINES then
          keys = "i"
        end
      else
        keys = r.chance(0.3) and r.pick(LEAVE) or r.pick(INSERT)
      end
      child.type_keys(keys)
      log[#log + 1] = keys
      mode = child.api.nvim_get_mode().mode
    end
    local got = child.lua(GRAB)
    local want = from_scratch(
      child.api.nvim_buf_get_lines(0, 0, -1, false),
      child.api.nvim_win_get_cursor(0),
      mode
    )
    local d = diff(got, want)
    if d then
      return ("зерно %d (%s), шаг %d, режим %s, клавиши: %s\n%s\n--- документ ---\n%s"):format(
        seed,
        reveal[1],
        step,
        mode,
        table.concat(log, " "),
        d,
        table.concat(child.api.nvim_buf_get_lines(0, 0, -1, false), "⏎\n")
      )
    end
  end
end

T["после цепочки движений, смен режима и правок экран равен раскраске с нуля"] = function()
  -- предпосылка: снятие есть — курсор на выноске в строке 1, виден исходный символ
  start(child, nil)
  child.api.nvim_buf_set_lines(0, 0, -1, false, { POOL[1], POOL[2] })
  child.bo.filetype = "markdown"
  child.api.nvim_win_set_cursor(0, { 1, 0 })
  local first = child.lua(GRAB).text[1]
  MiniTest.expect.equality(
    { revealed = vim.startswith(first, POOL[1]), screen = first },
    { revealed = true, screen = first }
  )
  local seeds = {}
  if vim.env.MD_CALLOUTS_SEED then
    seeds = { tonumber(vim.env.MD_CALLOUTS_SEED) }
  else
    for i = 1, CHAINS do
      seeds[i] = 4000000 + i
    end
  end
  local fails = {}
  for _, seed in ipairs(seeds) do
    local err = chain(seed)
    if err then
      fails[#fails + 1] = err
      break
    end
  end
  exam.fail_if(fails, "закон «цепочка = с нуля»")
end

return T
