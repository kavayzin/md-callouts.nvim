-- Законы выноски на случайных документах (#2, критерий 6): свойства, которые обязаны держаться
-- без эталона. Генератор с зерном; зерно падения печатается. Быстрый срез — 200 документов,
-- полный (bin/exam) — 5000.
local MiniTest = require("mini.test")
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      child.boot()
      child.lua([==[
        local probe, gen = require("exam.probe"), require("exam.gen")
        _G.law = function(name, from, count)
          local fails = {}
          for seed = from, from + count - 1 do
            local ok, err = _G[name](gen.doc(seed))
            if not ok then
              fails[#fails + 1] = ("зерно %d: %s\n--- документ ---\n%s"):format(seed, err, table.concat(gen.doc(seed), "⏎\n"))
              break
            end
          end
          return fails
        end
        local function icons(p)
          local out = {}
          for _, s in ipairs(p) do
            local row, col, sym = s:match("^I:(%d+):(%d+):(.*)$")
            if row then out[#out + 1] = { tonumber(row), tonumber(col), sym } end
          end
          return out
        end
        local function rows_of(p, kind)
          local out = {}
          for _, s in ipairs(p) do if s:sub(1, 1) == kind then out[#out + 1] = s end end
          return out
        end
        -- Экранирование символа снимает ровно эту выноску: остальные иконки на месте.
        _G.escape = function(lines)
          local p = probe.render(lines)
          for _, ic in ipairs(icons(p)) do
            local row, col = ic[1], ic[2]
            local copy = vim.list_slice(lines)
            copy[row + 1] = copy[row + 1]:sub(1, col) .. "\\" .. copy[row + 1]:sub(col + 1)
            local want = {}
            for _, s in ipairs(rows_of(p, "I")) do
              if s ~= ("I:%d:%d:%s"):format(row, col, ic[3]) then want[#want + 1] = s end
            end
            local got = rows_of(probe.render(copy), "I")
            if not probe.same(got, want) then
              return false, ("экранирован символ %d:%d\n%s"):format(row, col, probe.diff(got, want))
            end
          end
          return true
        end
        -- Документ во вложенной цитате («> > » перед каждой строкой, табы как есть) — те же выноски,
        -- иконка и цвет на 4 байта правее. Префикс в 4 колонки сохраняет шаги табов CommonMark
        -- (опыт research: эталон, 0 нарушений на 20 000 документах, 18 254 из них с табами).
        _G.quote = function(lines)
          local want = {}
          for _, s in ipairs(probe.render(lines)) do
            local row, col, sym = s:match("^I:(%d+):(%d+):(.*)$")
            local crow, from, to, csym = s:match("^C:(%d+):(%d+):(%d+):(.*)$")
            if row then
              want[#want + 1] = ("I:%d:%d:%s"):format(row, col + 4, sym)
            elseif crow then
              want[#want + 1] = ("C:%d:%d:%d:%s"):format(crow, from + 4, to + 4, csym)
            else
              want[#want + 1] = s
            end
          end
          table.sort(want)
          local got = probe.render(vim.tbl_map(function(l) return "> > " .. l end, lines))
          if not probe.same(got, want) then return false, "во вложенной цитате\n" .. probe.diff(got, want) end
          return true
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
          return true
        end
        -- Выноска в строке r зависит только от строк 1..r: обрезка документа после r её не меняет
        -- (опыт research: эталон, 0 нарушений на 250 008 строках).
        _G.prefix = function(lines)
          local full = {}
          for _, ic in ipairs(icons(probe.render(lines))) do full[ic[1]] = ic[2] .. ic[3] end
          for r = 0, #lines - 1 do
            local cut = {}
            for _, ic in ipairs(icons(probe.render(vim.list_slice(lines, 1, r + 1)))) do cut[ic[1]] = ic[2] .. ic[3] end
            if full[r] ~= cut[r] then
              return false, ("строка %d: в документе %s, в его начале до неё %s"):format(r, tostring(full[r]), tostring(cut[r]))
            end
          end
          return true
        end
      ]==])
    end,
    post_once = child.stop,
  },
})

local COUNT = exam.full and 5000 or 200

for _, law in ipairs({
  {
    "escape",
    "экранированный символ — не выноска, соседние выноски не меняются",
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
    exam.fail_if(
      child.lua("return _G.law(...)", { law[1], 3000000, COUNT }),
      "закон «" .. law[2] .. "»"
    )
  end
end

return T
