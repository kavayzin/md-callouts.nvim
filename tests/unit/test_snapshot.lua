-- Снимок: разбор с нуля, пересчёт после правки (закон префикса), слияние правок, нагрузка 10 000 строк.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local gen = require("exam.gen")
local load = require("exam.load")
local corpus = require("exam.corpus")
local support = require("unit.support")
local Edit = require("md_callouts.domain.edit")
local Snapshot = require("md_callouts.domain.snapshot")

local kinds

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      kinds = support.kinds()
    end,
  },
})

local function same_snapshot(label, got, want)
  support.same(label .. ": строк", got:line_count(), want:line_count())
  for i = 1, want:line_count() + 1 do
    if not got.states[i]:equals(want.states[i]) then
      error(
        ("%s: состояние строки %d расходится с разбором с нуля"):format(
          label,
          i
        ),
        0
      )
    end
  end
  support.same(label .. ": раскраска", support.projection(got), support.projection(want))
end

-- Случайная правка текста: строки first..last_old заменены новыми из других зёрен генератора.
local function random_edit(r, lines, seed)
  local count = #lines
  local first = r.int(count + 1) - 1
  local last_old = math.min(first + r.int(4) - 1, count)
  local fresh = gen.doc(seed + 7919)
  local new = {}
  for i = 1, r.int(4) - 1 do
    new[i] = fresh[i] or ""
  end
  local out = vim.list_slice(lines, 1, first)
  vim.list_extend(out, new)
  vim.list_extend(out, vim.list_slice(lines, last_old + 1))
  local last_new = first + #new
  if #out == 0 then
    -- в буфере Neovim всегда есть строка: после удаления всего остаётся пустая
    out, last_new = { "" }, 1
  end
  return out, Edit.new(first, last_old, last_new)
end

T["разбор с нуля: раскраска строки и число строк"] = function()
  local snapshot = Snapshot.scan({ "- ! a", "", "> - ? b", "c" }, kinds)
  eq(snapshot:line_count(), 4)
  eq(snapshot:painting(0).kind.symbol, "!")
  eq(snapshot:painting(1), nil)
  eq(snapshot:painting(2).kind.symbol, "?")
  -- ленивая строка продолжает абзац выноски и красится в её цвет от первого непробельного знака
  eq(snapshot:painting(3).color, { col = 0, end_col = 1 })
  eq(snapshot:painting(4), nil)
end

T["пустой текст — одна строка без раскраски"] = function()
  local snapshot = Snapshot.scan({}, kinds)
  eq(snapshot:line_count(), 1)
  eq(snapshot:painting(0), nil)
  eq(Snapshot.scan({ "" }, kinds):line_count(), 1)
end

T["снимок равен разбору по строкам: состояние в начале каждой строки и после последней"] = function()
  local scan = require("md_callouts.domain.scan")
  local State = require("md_callouts.domain.state")
  for seed = 1, 300 do
    local lines = gen.doc(seed)
    local snapshot = Snapshot.scan(lines, kinds)
    local state = State.initial()
    for row, line in ipairs(lines) do
      support.same(
        ("зерно %d, строка %d"):format(seed, row),
        snapshot.states[row]:equals(state),
        true
      )
      local painting
      state, painting = scan.line(state, line, kinds)
      eq(snapshot:painting(row - 1), painting)
    end
    eq(snapshot.states[#lines + 1]:equals(state), true)
  end
end

T["пересчёт после правки равен разбору с нуля, ответ — строки до схождения"] = function()
  local converged_early = 0
  for seed = 1, 1500 do
    local r = gen.rng(seed)
    local lines = gen.doc(seed)
    local snapshot = Snapshot.scan(lines, kinds)
    local new_lines, edit = random_edit(r, lines, seed)
    local got, range = snapshot:rescan(edit, #new_lines, function(row)
      return new_lines[row + 1]
    end, kinds)
    local label = ("зерно %d, правка %s"):format(
      seed,
      vim.inspect(edit, { newline = " ", indent = "" })
    )
    same_snapshot(label, got, Snapshot.scan(new_lines, kinds))
    -- ответ: от правленой строки, не короче первой после неё, не дальше конца текста
    support.same(label .. ": начало ответа", range.first, edit.first)
    if
      range.last < range.first
      or range.last > #new_lines
      or range.last < math.min(edit.last_new, #new_lines)
    then
      error(label .. ": ответ " .. vim.inspect(range), 0)
    end
    if range.last < #new_lines then
      converged_early = converged_early + 1
    end
  end
  eq(converged_early > 100, true)
end

T["правка в хвост: пересчёт равен разбору с нуля, край first == line_count — пустой отрезок до конца"] = function()
  for seed = 1, 600 do
    local lines = gen.doc(seed)
    local snapshot = Snapshot.scan(lines, kinds)
    local count = #lines
    -- удалить хвост: строки count-k .. count
    local k = math.min(gen.rng(seed).int(3), count - 1)
    local kept = vim.list_slice(lines, 1, count - k)
    local got, range = snapshot:rescan(Edit.new(count - k, count, count - k), #kept, function(row)
      return kept[row + 1]
    end, kinds)
    same_snapshot(
      ("зерно %d: удаление хвоста"):format(seed),
      got,
      Snapshot.scan(kept, kinds)
    )
    support.same(("зерно %d: край"):format(seed), range.last, #kept)
    if k == 0 then
      eq(range, { first = count, last = count })
    end
    -- дописать строки после последней
    local tail = gen.doc(seed + 1)
    local grown = vim.list_extend(vim.list_slice(lines), tail)
    got, range = snapshot:rescan(Edit.new(count, count, #grown), #grown, function(row)
      return grown[row + 1]
    end, kinds)
    same_snapshot(
      ("зерно %d: дописанный хвост"):format(seed),
      got,
      Snapshot.scan(grown, kinds)
    )
    support.same(
      ("зерно %d: край при дописывании"):format(seed),
      range.last,
      #grown
    )
  end
end

T["правка не меняет прежний снимок"] = function()
  local lines = { "- ! a", "text", "- ? b" }
  local snapshot = Snapshot.scan(lines, kinds)
  local before = support.projection(snapshot)
  local after = { "- ! a", "- & new", "text", "- ? b" }
  snapshot:rescan(Edit.new(1, 1, 2), 4, function(row)
    return after[row + 1]
  end, kinds)
  eq(support.projection(snapshot), before)
  eq(snapshot:line_count(), 3)
end

T["слияние правок: одна правка, покрывающая обе, даёт тот же снимок, что две подряд"] = function()
  for seed = 1, 1500 do
    local r = gen.rng(seed)
    local lines = gen.doc(seed)
    local snapshot = Snapshot.scan(lines, kinds)
    local mid, first = random_edit(r, lines, seed)
    local last, second = random_edit(r, mid, seed + 1)
    local merged = first:merge(second)
    local label = ("зерно %d, правки %s + %s = %s"):format(
      seed,
      vim.inspect(first, { newline = " ", indent = "" }),
      vim.inspect(second, { newline = " ", indent = "" }),
      vim.inspect(merged, { newline = " ", indent = "" })
    )
    -- слитая правка покрывает обе: строки до неё и после неё в двух текстах те же
    for row = 0, merged.first - 1 do
      support.same(label .. ": строка до", last[row + 1], lines[row + 1])
    end
    local tail = #lines - merged.last_old
    for k = 1, tail do
      support.same(label .. ": строка после", last[#last - k + 1], lines[#lines - k + 1])
    end
    support.same(label .. ": длина", #last - #lines, merged.last_new - merged.last_old)
    local got = snapshot:rescan(merged, #last, function(row)
      return last[row + 1]
    end, kinds)
    same_snapshot(label, got, Snapshot.scan(last, kinds))
  end
end

T["слияние правок: примеры"] = function()
  local function merge(a, b)
    local e = Edit.new(unpack(a)):merge(Edit.new(unpack(b)))
    return { e.first, e.last_old, e.last_new }
  end
  eq(merge({ 2, 3, 4 }, { 10, 11, 12 }), { 2, 10, 12 })
  eq(merge({ 10, 11, 12 }, { 2, 3, 4 }), { 2, 11, 13 })
  eq(merge({ 2, 4, 5 }, { 3, 4, 6 }), { 2, 4, 7 })
  eq(merge({ 2, 2, 5 }, { 3, 4, 3 }), { 2, 2, 4 })
  eq(merge({ 0, 0, 1 }, { 1, 1, 2 }), { 0, 0, 2 })
end

T["нагрузка: раскраска документов экзамена на 10 000 строк равна ответу эталона по отпечатку"] = function()
  local fixture = corpus.load(corpus.load_fixture)["10000"]
  for name, lines in pairs(load.states(10000)) do
    local got = load.digest(support.render(lines, kinds))
    local want = fixture[name].projection
    support.same("состояние " .. name, got, want)
  end
end

T["нагрузка: разбор 10 000 строк — медиана не больше 30 мс"] = function()
  -- чистый дочерний Neovim: куча и JIT прошлых тестов замера не искажают
  local child = MiniTest.new_child_neovim()
  child.restart({ "-u", "tests/init.lua" })
  local times = child.lua([[
    local load = require("exam.load")
    local kinds = require("unit.support").kinds()
    local Snapshot = require("md_callouts.domain.snapshot")
    local lines = load.document(10000)
    for _ = 1, 3 do
      Snapshot.scan(lines, kinds) -- прогрев JIT
    end
    local times = {}
    for i = 1, 11 do
      collectgarbage()
      local t0 = os.clock()
      Snapshot.scan(lines, kinds)
      times[i] = (os.clock() - t0) * 1000
    end
    table.sort(times)
    return times
  ]])
  child.stop()
  print(
    ("Snapshot.scan, 10 000 строк: медиана %.1f мс, лучший %.1f, худший %.1f"):format(
      times[6],
      times[1],
      times[11]
    )
  )
  eq(times[6] <= 30, true)
end

T["нагрузка: пересчёт правки в середине 10 000 строк не дольше 100 мс"] = function()
  local lines = load.document(10000)
  local snapshot = Snapshot.scan(lines, kinds)
  local row = 5000
  local edited = vim.list_slice(lines)
  edited[row + 1] = "- ! " .. edited[row + 1]
  local t0 = vim.uv.hrtime()
  local got = snapshot:rescan(Edit.new(row, row + 1, row + 1), #edited, function(r)
    return edited[r + 1]
  end, kinds)
  local ms = (vim.uv.hrtime() - t0) / 1e6
  print(("Snapshot:rescan, 10 000 строк: %.1f мс"):format(ms))
  eq(ms <= 100, true)
  eq(got:painting(row) ~= nil, true)
end

return T
