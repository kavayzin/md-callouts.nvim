-- Э3. Правки: случайные цепочки по 50 правок (вставка и удаление строк и знаков, разрыв и склейка,
-- undo и redo, заборы кода, замена буфера, :e!, несколько правок за один такт — :g, :s, правки LSP —
-- и правки, когда текущий буфер другой). После каждой правки метки в буфере не позже SETTLE_MS равны
-- раскраске того же текста с нуля (#2, «Поведение»: раскраска следует за текстом без мусора).
-- Раскраску с нуля считает второй дочерний Neovim (эталон в другом процессе: в том же процессе его
-- буфер и FileType могли перерисовать проверяемый — находка Н1 вердикта 7811418625). Метки свидетеля
-- (второго открытого буфера) не меняются никогда. Ждёт родитель: правящий Neovim между запросами
-- простаивает в своём цикле, как у пользователя. В конце цепочки — тишина: метки те же ещё SETTLE_MS,
-- а взведённых таймеров у плагина нет (К5).
-- Быстрый срез — 20 цепочек, полный (bin/exam) — 1000. bin/exam edits <зерно> — одна цепочка.
local MiniTest = require("mini.test")
local exam = require("exam.child")
local probe = require("exam.probe")
local child, reference = exam.new(), exam.new()

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      child.boot()
      reference.boot()
    end,
    post_case = function()
      child.assert_clean()
      reference.assert_clean()
    end,
    post_once = function()
      child.stop()
      reference.stop()
    end,
  },
})

local CHAINS = exam.full and 1000 or 20
local STEPS = 50

-- Метки правленого буфера и свидетеля приходят к ожиданию не позже SETTLE_MS (ждёт родитель).
local function converge(want, witness)
  local deadline = vim.uv.hrtime() + probe.SETTLE_MS * 1e6
  local got = child.probe("chain_state")
  while not (probe.same(got.buf, want) and probe.same(got.witness, witness)) do
    if vim.uv.hrtime() > deadline then
      return got
    end
    vim.uv.sleep(2)
    got = child.probe("chain_state")
  end
end

local function chain(seed, timers0)
  local start = child.probe("chain_start", seed)
  local witness = reference.probe("render", start.witness)
  local function fail(step, what, got, want, lines)
    child.probe("chain_done")
    local msg = ("зерно %d, шаг %d (%s): метки не равны раскраске с нуля"):format(
      seed,
      step,
      what
    )
    if not probe.same(got.witness, witness) then
      msg = msg
        .. "\nсвидетель (другой буфер) изменился:\n"
        .. probe.diff(got.witness, witness)
    end
    return ("%s\n%s\n--- документ ---\n%s"):format(
      msg,
      probe.diff(got.buf, want),
      table.concat(lines, "⏎\n")
    )
  end
  local want = reference.probe("render", start.lines)
  local got = converge(want, witness)
  if got then
    return fail(0, "открытие", got, want, start.lines)
  end
  local what, lines = "открытие", start.lines
  for step = 1, STEPS do
    local s = child.probe("chain_step")
    what, lines = s.what, s.lines
    want = reference.probe("render", lines)
    got = converge(want, witness)
    if got then
      return fail(step, what, got, want, lines)
    end
  end
  -- тишина после последней правки: те же метки ещё SETTLE_MS, отложенной работы не осталось
  vim.uv.sleep(probe.SETTLE_MS)
  got = child.probe("chain_state")
  if not (probe.same(got.buf, want) and probe.same(got.witness, witness)) then
    return fail(STEPS, "пауза после " .. what, got, want, lines)
  end
  if got.timers > timers0 then
    child.probe("chain_done")
    return ("зерно %d: после сходимости взведено таймеров %d (до setup %d): отложенная работа не кончилась"):format(
      seed,
      got.timers,
      timers0
    )
  end
  child.probe("chain_done")
end

local single = tonumber(vim.env.MD_CALLOUTS_SEED or "")
local name = single
    and ("одна цепочка зерна %d по %d правок (повтор, не экзамен)"):format(
      single,
      STEPS
    )
  or ("%d цепочек по %d правок: метки равны раскраске с нуля после каждой"):format(
    CHAINS,
    STEPS
  )

T[name] = function()
  local timers0 = child.probe("timers")
  child.ensure_setup()
  reference.ensure_setup()
  local from, count = single or 4000001, single and 1 or CHAINS
  for seed = from, from + count - 1 do
    local err = chain(seed, timers0)
    if err then
      error(("Э3: %s\n\nповтор: bin/exam edits %d"):format(err, seed), 0)
    end
  end
end

return T
