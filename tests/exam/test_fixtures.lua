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
  local f = described(corpus.fuzz_fixture, corpus.fuzz_docs(corpus.FIXTURE_SEEDS))
  eq(f.seeds, corpus.FIXTURE_SEEDS)
  eq(corpus.FAST_SEEDS <= f.seeds, true)
end

T["фикстура нагрузки описывает эти документы нагрузки"] = function()
  local load = require("exam.load")
  local f = corpus.load(corpus.load_fixture)
  for _, n in ipairs(load.SIZES) do
    for name, lines in pairs(load.states(n)) do
      eq(
        { n, name, f[tostring(n)][name].doc },
        { n, name, vim.fn.sha256(table.concat(lines, "\n")) }
      )
    end
  end
end

if require("exam.child").full then
  T["фикстура нагрузки совпадает с эталоном, запущенным заново"] = function()
    eq(corpus.load_answers(), corpus.load(corpus.load_fixture))
  end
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

T["корпус Э1 ставит каждый символ видов экзамена и его запись с косой"] = function()
  local spec = require("exam.spec")
  local text = {}
  for _, d in ipairs(corpus.spec_docs()) do
    text[#text + 1] = table.concat(d.lines, "\n")
  end
  text = table.concat(text, "\n")
  local missing = {}
  for _, s in ipairs(spec.symbols) do
    if
      not text:find(" " .. s .. " ", 1, true) or not text:find(spec.escaped(s) .. " ", 1, true)
    then
      missing[#missing + 1] = s
    end
  end
  eq(missing, {})
end

T["выноски Э1 и Э2 есть у каждого вида экзамена, у составных и записанных с косой"] = function()
  local by, escaped = {}, 0
  for _, path in ipairs({ corpus.spec_fixture, corpus.fuzz_fixture }) do
    for _, list in pairs(corpus.load(path).callouts) do
      for _, c in ipairs(require("exam.probe").decode(list)) do
        by[c.sym] = (by[c.sym] or 0) + 1
        if c.len > #c.sym then
          escaped = escaped + 1
        end
      end
    end
  end
  local missing = {}
  for _, s in ipairs(require("exam.probe").symbols()) do
    if not by[s] then
      missing[#missing + 1] = s
    end
  end
  eq({ missing = missing, escaped = escaped > 0 }, { missing = {}, escaped = true })
end

return T
