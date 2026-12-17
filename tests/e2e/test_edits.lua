-- Э3. Правки: случайные цепочки по 50 правок (вставка и удаление строк и знаков, разрыв и склейка,
-- undo и redo, открывающая ``` выше выносок и её удаление). После каждой правки метки в буфере
-- равны раскраске того же текста с нуля (#2, «Поведение»: раскраска следует за текстом без мусора).
-- Быстрый срез — 20 цепочек, полный (bin/exam) — 1000. MD_CALLOUTS_SEED=<зерно> — одна цепочка.
local MiniTest = require("mini.test")
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      child.boot()
    end,
    post_once = child.stop,
  },
})

local CHAINS = exam.full and 1000 or 20
local STEPS = 50

T[("%d цепочек по %d правок: метки равны раскраске с нуля после каждой"):format(
  CHAINS,
  STEPS
)] = function()
  child.ensure_setup()
  local single = tonumber(vim.env.MD_CALLOUTS_SEED or "")
  local from, count = single or 4000001, single and 1 or CHAINS
  for seed = from, from + count - 1 do
    local err = child.lua("return require('exam.probe').edit_chain(...)", { seed, STEPS })
    if err ~= nil and err ~= vim.NIL then
      error(("Э3: %s\n\nповтор: MD_CALLOUTS_SEED=%d bin/exam edits"):format(err, seed), 0)
    end
  end
end

return T
