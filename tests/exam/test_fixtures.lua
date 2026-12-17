-- Самопроверка экзамена: фикстуры эталона описывают ровно этот корпус и этот генератор.
-- Сменился генератор или корпус — bin/exam fixtures (нужен node), иначе Э1/Э2 сверяют не то.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local corpus = require("exam.corpus")

local T = MiniTest.new_set()

T["фикстура Э1 описывает этот корпус спецификации"] = function()
  eq(corpus.load(corpus.spec_fixture).corpus, #corpus.spec_docs())
end

T["фикстура Э2 описывает этот генератор"] = function()
  local f = corpus.load(corpus.fuzz_fixture)
  eq(f.seeds, corpus.FAST_SEEDS)
  eq(corpus.fingerprint(f.seeds), f.fingerprint)
end

T["генератор детерминирован: одно зерно — один документ"] = function()
  local gen = require("exam.gen")
  for seed = 1, 50 do
    eq(gen.doc(seed), gen.doc(seed))
  end
  eq(gen.doc(1) ~= gen.doc(2), true)
end

T["грамматика примеров покрывает оба вердикта"] = function()
  local yes, no = 0, 0
  for _, c in ipairs(require("exam.cases")) do
    if #c[2] > 0 then
      yes = yes + 1
    else
      no = no + 1
    end
  end
  eq(yes >= 15 and no >= 15, true)
end

return T
