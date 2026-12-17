-- Самопроверка экзамена: фикстуры эталона описывают ровно эти документы (отпечаток) и ровно те ответы,
-- что записал эталон (сумма). Сменился генератор, корпус или примеры — bin/exam fixtures (нужен node);
-- правка ответов мимо эталона ломает сумму. Полный экзамен сверяет ответы с эталоном заново.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local corpus = require("exam.corpus")

local T = MiniTest.new_set()

local function described(path, docs)
  local f = corpus.load(path)
  eq({ fingerprint = f.fingerprint, digest = f.digest }, {
    fingerprint = corpus.fingerprint(docs),
    digest = corpus.digest(f.callouts),
  })
  return f
end

T["фикстура примеров грамматики описывает эти примеры"] = function()
  described(corpus.cases_fixture, corpus.case_docs())
end

T["фикстура Э1 описывает этот корпус спецификации"] = function()
  described(corpus.spec_fixture, corpus.spec_docs())
end

T["фикстура Э2 описывает этот генератор"] = function()
  local f = described(corpus.fuzz_fixture, corpus.fuzz_docs(corpus.FAST_SEEDS))
  eq(f.seeds, corpus.FAST_SEEDS)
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

T["корпус Э1 ставит каждый из семи символов"] = function()
  local seen = {}
  for _, d in ipairs(corpus.spec_docs()) do
    for _, l in ipairs(d.lines) do
      for _, s in ipairs(require("exam.spec").symbols) do
        if l:find("\\" .. s, 1, true) then
          seen[s] = (seen[s] or 0) + 1
        end
      end
    end
  end
  eq(vim.tbl_count(seen), 7)
end

return T
