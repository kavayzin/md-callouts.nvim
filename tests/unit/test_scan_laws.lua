-- Законы автомата на случайных строках: каждый с явным зерном, зерно падения печатается.
--   · `starts.can_open` «нет» ⇒ `opener.open` ничего не открывает;
--   · строка без смены состояния возвращает прежнее состояние тем же объектом (`rawequal`);
--   · состояние зависит только от строк до него (закон префикса).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local gen = require("exam.gen")
local corpus = require("exam.corpus")
local support = require("unit.support")
local continue = require("md_callouts.domain.continue")
local leaf_step = require("md_callouts.domain.leaf_step")
local opener = require("md_callouts.domain.opener")
local scan = require("md_callouts.domain.scan")
local starts = require("md_callouts.domain.starts")
local State = require("md_callouts.domain.state")
local Snapshot = require("md_callouts.domain.snapshot")

local kinds

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      kinds = support.kinds()
    end,
  },
})

local SEEDS = 3000

-- Документ зерна как состояния и строки: на каждой строке — состояние в её начале.
local function each_line(seed, f)
  local state = State.initial()
  for row, line in ipairs(gen.doc(seed)) do
    local next_state = f(state, line, row)
    state = next_state
  end
end

T["starts.can_open «нет» — opener.open ничего не открывает: ни контейнера, ни листа, кроме абзаца"] = function()
  local asked, denied = 0, 0
  for seed = 1, SEEDS do
    each_line(seed, function(state, line, row)
      local containers = state.containers
      local matched, col, column = continue.containers(containers, line)
      local leaf = state.leaf
      if matched == #containers and leaf then
        local after, consumed = leaf_step.continue(leaf, line, col, column)
        if consumed then
          return scan.line(state, line, kinds)
        end
        leaf = after
      end
      asked = asked + 1
      if not starts.can_open(line, col, column) then
        denied = denied + 1
        local after_containers, after_leaf, painting =
          opener.open(containers, matched, leaf, line, col, column, kinds)
        -- либо абзац продолжен (те же значения), либо контейнеры не больше продолженных и нет листа, кроме
        -- нового обычного абзаца
        local continued = rawequal(after_containers, containers) and rawequal(after_leaf, leaf)
        local ok = continued
          or (
            #after_containers <= matched
            and (after_leaf == nil or after_leaf.type == "paragraph")
            and painting == nil
          )
        if not ok then
          error(
            ("зерно %d, строка %d: %s: открыто лишнее"):format(
              seed,
              row,
              vim.inspect(line)
            ),
            0
          )
        end
      end
      return (scan.line(state, line, kinds))
    end)
  end
  eq(denied > asked / 10, true)
end

T["строка без смены состояния возвращает то же состояние тем же объектом"] = function()
  local same = 0
  for seed = 1, SEEDS do
    each_line(seed, function(state, line, row)
      local after = scan.line(state, line, kinds)
      if after:equals(state) then
        same = same + 1
        if not rawequal(after, state) then
          error(
            ("зерно %d, строка %d: %s: состояние равно прежнему, но объект новый"):format(
              seed,
              row,
              vim.inspect(line)
            ),
            0
          )
        end
      end
      return after
    end)
  end
  eq(same > 1000, true)
end

T["закон префикса: состояние строки зависит только от строк до неё"] = function()
  for seed = 1, 500 do
    local lines = gen.doc(seed)
    local whole = Snapshot.scan(lines, kinds)
    for cut = 1, #lines do
      local head = Snapshot.scan(vim.list_slice(lines, 1, cut), kinds)
      for i = 1, cut + 1 do
        if not head.states[i]:equals(whole.states[i]) then
          error(
            ("зерно %d: состояние строки %d зависит от строк после неё"):format(
              seed,
              i
            ),
            0
          )
        end
      end
    end
  end
end

T["закон: на документах Э1 состояние строки без смены не выделяет память"] = function()
  local docs = corpus.spec_docs()
  local shared, total = 0, 0
  for i = 1, #docs, 20 do
    local snapshot = Snapshot.scan(docs[i].lines, kinds)
    for row = 2, snapshot:line_count() + 1 do
      total = total + 1
      local a, b = snapshot.states[row - 1], snapshot.states[row]
      if a:equals(b) then
        if not rawequal(a, b) then
          error(
            ("%s: строка %d: равные состояния — разные объекты"):format(
              docs[i].id,
              row
            ),
            0
          )
        end
        shared = shared + 1
      end
    end
  end
  eq(shared > 0 and total > shared, true)
end

T["быстрый путь не отличается от общего: пустая строка при закрытом листе и продолжение абзаца"] = function()
  local lines = { "text", "more", "", "", "- ! a", "  b", "", "- x" }
  local snapshot = Snapshot.scan(lines, kinds)
  -- состояния на строках 1→2 (продолжение абзаца), 3→4 (пустая после пустой) — те же объекты
  eq(rawequal(snapshot.states[2], snapshot.states[3]), true)
  eq(rawequal(snapshot.states[4], snapshot.states[5]), true)
end

return T
