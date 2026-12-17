-- Законы выноски на случайных документах (#2, критерий 6): свойства модели символа (решение владельца
-- 7809742004), которые обязаны держаться без эталона. Генератор с зерном; зерно падения печатается. Быстрый срез — 20 документов,
-- полный (bin/exam) — 5000.
local MiniTest = require("mini.test")
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({
  hooks = exam.hooks(child, "once", function()
    child.lua([==[
      local probe, gen, spec = require("exam.probe"), require("exam.gen"), require("exam.spec")
      -- ответ: { fails, checked } — checked — сколько выносок закон проверил (находка Э-8: на пустой
      -- проекции закон проходит вхолостую)
      _G.law = function(name, from, count)
        local fails, checked = {}, 0
        for seed = from, from + count - 1 do
          local ok, err = _G[name](gen.doc(seed))
          if not ok then
            fails[#fails + 1] = ("зерно %d: %s\n--- документ ---\n%s"):format(seed, err, table.concat(gen.doc(seed), "⏎\n"))
            break
          end
          checked = checked + err
        end
        return { fails = fails, checked = checked }
      end
      -- выноски проекции: { row, col, stop, sym } — якорь символа и вид по цвету строки маркера
      local function callouts(p)
        local sym_of, out = {}, {}
        for _, s in ipairs(p) do
          local row, sym = s:match("^C:(%d+):%d+:%d+:(.*)$")
          if row then sym_of[tonumber(row)] = sym_of[tonumber(row)] or sym end
        end
        for _, s in ipairs(p) do
          local row, col, stop = s:match("^S:(%d+):(%d+):(%d+)$")
          if row then out[#out + 1] = { tonumber(row), tonumber(col), tonumber(stop), sym_of[tonumber(row)] } end
        end
        return out
      end
      -- сдвиг проекции в строке row на k байт правее от байта from (якорь и концы цвета)
      local function shifted(p, row, from, k)
        local out = {}
        for _, s in ipairs(p) do
          local kind, r, a, b, rest = s:match("^(%u):(%d+):(%d+):(%d+)(.*)$")
          if kind and tonumber(r) == row then
            a, b = tonumber(a), tonumber(b)
            out[#out + 1] = ("%s:%d:%d:%d%s"):format(kind, row, a >= from and a + k or a, b >= from and b + k or b, rest)
          else
            out[#out + 1] = s
          end
        end
        table.sort(out)
        return out
      end
      -- Запись с косой: символ выноски, записанный с косой перед каждым знаком пунктуации, — та же
      -- выноска того же вида; меняются только байты её строки, остальные выноски — нет.
      _G.escape = function(lines)
        local p = probe.render(lines)
        for _, c in ipairs(callouts(p)) do
          local row, col, stop, sym = c[1], c[2], c[3], c[4]
          local line = lines[row + 1]
          local written = spec.escaped(sym)
          local copy = vim.list_slice(lines)
          copy[row + 1] = line:sub(1, col) .. written .. line:sub(stop + 1)
          local k = #written - (stop - col)
          local want = shifted(p, row, col + 1, k)
          local got = probe.render(copy)
          if not probe.same(got, want) then
            return false, ("символ %q в %d:%d записан как %q\n%s"):format(sym, row, col, written, probe.diff(got, want))
          end
        end
        return true, #callouts(p)
      end
      -- Слово целиком: символ выноски с буквой следом — уже не символ; снимается ровно эта выноска.
      _G.word = function(lines)
        local p = probe.render(lines)
        for _, c in ipairs(callouts(p)) do
          local row, stop = c[1], c[3]
          local line = lines[row + 1]
          local copy = vim.list_slice(lines)
          copy[row + 1] = line:sub(1, stop) .. "x" .. line:sub(stop + 1)
          local before, after = {}, {}
          for _, o in ipairs(callouts(p)) do
            if o[1] ~= row then before[#before + 1] = table.concat(o, ":") end
          end
          for _, o in ipairs(callouts(probe.render(copy))) do after[#after + 1] = table.concat(o, ":") end
          if table.concat(before, " ") ~= table.concat(after, " ") then
            return false, ("слово %q в строке %d: выноски %s, ожидались %s"):format(
              line:sub(c[2] + 1, stop) .. "x", row, table.concat(after, " "), table.concat(before, " "))
          end
        end
        return true, #callouts(p)
      end
      -- Документ во вложенной цитате («> > » перед каждой строкой, табы как есть) — те же выноски,
      -- якорь и цвет на 4 байта правее. Префикс в 4 колонки сохраняет шаги табов CommonMark
      -- (опыт research: эталон, 0 нарушений на 20 000 документах, 18 254 из них с табами).
      _G.quote = function(lines)
        local want = {}
        local p = probe.render(lines)
        for _, s in ipairs(p) do
          local kind, row, a, b, rest = s:match("^(%u):(%d+):(%d+):(%d+)(.*)$")
          if kind then
            want[#want + 1] = ("%s:%d:%d:%d%s"):format(kind, row, a + 4, b + 4, rest)
          else
            want[#want + 1] = s
          end
        end
        table.sort(want)
        local got = probe.render(vim.tbl_map(function(l) return "> > " .. l end, lines))
        if not probe.same(got, want) then return false, "во вложенной цитате\n" .. probe.diff(got, want) end
        return true, #callouts(p)
      end
      -- Документ внутри блока кода (забор длиннее любого в документе) — ни одной выноски.
      _G.fenced = function(lines)
        for _, f in ipairs({ string.rep("`", 40), string.rep("~", 40) }) do
          local copy = { f }
          vim.list_extend(copy, lines)
          copy[#copy + 1] = f
          local got = probe.render(copy)
          if #got > 0 then return false, "внутри " .. f:sub(1, 3) .. "…\n" .. probe.diff(got, {}) end
        end
        return true, #callouts(probe.render(lines))
      end
      -- Выноска в строке r зависит только от строк 1..r: обрезка документа после r её не меняет
      -- (опыт research: эталон, 0 нарушений на 250 008 строках).
      _G.prefix = function(lines)
        local full = {}
        for _, c in ipairs(callouts(probe.render(lines))) do full[c[1]] = table.concat(c, ":") end
        for r = 0, #lines - 1 do
          local cut = {}
          for _, c in ipairs(callouts(probe.render(vim.list_slice(lines, 1, r + 1)))) do cut[c[1]] = table.concat(c, ":") end
          if full[r] ~= cut[r] then
            return false, ("строка %d: в документе %s, в его начале до неё %s"):format(r, tostring(full[r]), tostring(cut[r]))
          end
        end
        return true, vim.tbl_count(full)
      end
    ]==])
  end),
})

local COUNT = exam.full and 5000 or 20
-- Наименьшее число выносок, которое каждый закон обязан проверить на COUNT документах (находка Э-8
-- вердикта 7813791596): половина того, что эталон видит в этих документах — 16 выносок в 20
-- документах (108 в 200) и 2439 в 5000 (зёрна 3000000…, генератор tests/exam/gen.lua).
local MIN_CHECKED = exam.full and 1219 or 8

for _, law in ipairs({
  {
    "escape",
    "символ, записанный с косой перед каждым знаком пунктуации, — та же выноска; соседние не меняются",
  },
  {
    "word",
    "символ с буквой следом — не выноска: символ — слово целиком; соседние не меняются",
  },
  {
    "quote",
    "документ во вложенной цитате сохраняет выноски, табы как есть",
  },
  {
    "fenced",
    "документ внутри блока кода не содержит выносок",
  },
  {
    "prefix",
    "выноска в строке зависит только от строк до неё включительно",
  },
}) do
  T[law[2]] = function()
    child.ensure_setup()
    local res = child.lua("return _G.law(...)", { law[1], 3000000, COUNT })
    exam.fail_if(res.fails, "закон «" .. law[2] .. "»")
    -- закон проверил не меньше MIN_CHECKED выносок: на пустой раскраске он не проходит вхолостую
    MiniTest.expect.equality(
      { law = law[1], enough = res.checked >= MIN_CHECKED, checked = res.checked },
      { law = law[1], enough = true, checked = res.checked }
    )
  end
end

return T
