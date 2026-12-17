-- Законы цвета вида (#6, критерий 1) на случайных строках — чистый расчёт `domain`, через конструктор набора
-- видов `Kinds.build` (каркас #2: сырая настройка `kinds` → набор или `nil, Refusal`). Решение владельца
-- 7810351446, п. 3: запись цвета — только `#rrggbb`, регистр любой; `#rgb`, имена, `NONE`, пустая строка — отказ.
-- Форма значения цвета — дело plan; законы её не фиксируют: цвет у вида есть, у записей одного числа он равен,
-- у разных — различен. Число в группе подсветки сверяет e2e (`tests/e2e/test_kind_color.lua`).
-- Генератор с зерном: MD_CALLOUTS_SEED — первое зерно; зерно падения печатается и повторяет его.
-- Быстрый срез — 300 записей каждого рода, полный (bin/exam) — 5000.
local MiniTest = require("mini.test")
local exam = require("exam.child")
local gen = require("exam.gen")

local T = MiniTest.new_set()

local COUNT = exam.full and 5000 or 300
local SEED = tonumber(vim.env.MD_CALLOUTS_SEED or "") or 6000000

local HEX = "0123456789abcdefABCDEF"
local NOT_HEX = { "g", "G", "z", "x", " ", "\t", "#", "-", ".", "é", "ｆ", "\0", "\n" }
local NAMES = { "red", "Red", "RED", "white", "NONE", "none", "fg", "bg", "Normal" }

local function hex(r, n)
  local s = {}
  for i = 1, n do
    local k = r.int(#HEX)
    s[i] = HEX:sub(k, k)
  end
  return table.concat(s)
end

-- Верная запись: решётка и шесть шестнадцатеричных цифр в случайном регистре.
local function good(seed)
  return "#" .. hex(gen.rng(seed), 6)
end

-- Неверная запись: от верной одна порча — длина, решётка, чужой знак, пробел вокруг, имя, тип.
local function bad(seed)
  local r = gen.rng(seed)
  local ok = hex(r, 6)
  local kind = r.int(9)
  if kind == 1 then -- длина 0..12, кроме 6 (`#rgb` — тоже отказ)
    local n = r.int(13) - 1
    if n == 6 then
      n = 3
    end
    return "#" .. hex(r, n)
  elseif kind == 2 then -- без решётки или с чужим префиксом
    return r.pick({ "", "0x", "##", "# ", "＃", "rgb:" }) .. ok
  elseif kind == 3 then -- чужой знак на месте цифры
    local i = r.int(6)
    return "#" .. ok:sub(1, i - 1) .. r.pick(NOT_HEX) .. ok:sub(i + 1)
  elseif kind == 4 then -- чужой знак вставлен
    local i = r.int(7)
    return "#" .. ok:sub(1, i - 1) .. r.pick(NOT_HEX) .. ok:sub(i)
  elseif kind == 5 then -- пробел вокруг
    local ws = r.pick({ " ", "\t", "\n", "  " })
    return r.chance(0.5) and ws .. "#" .. ok or "#" .. ok .. ws
  elseif kind == 6 then -- имя цвета
    return r.pick(NAMES)
  elseif kind == 7 then -- верная запись дважды или с альфой
    return "#" .. ok .. r.pick({ ok, hex(r, 2), "#" .. ok })
  elseif kind == 8 then -- не строка
    return r.pick({ tonumber(ok, 16), true, { "#" .. ok } })
  end
  return "" -- пустая строка
end

-- Набор с одним видом «!» цвета color (новый вид: имя и иконка свои).
local function build(color)
  local Kinds = require("md_callouts.domain.kinds")
  return Kinds.build({ ["!"] = { name = "Bang", icon = "B", color = color } })
end

local function color_of(color)
  local kinds, err = build(color)
  if not kinds then
    return nil, err
  end
  return kinds:get("!").color
end

local function show(v)
  return vim.inspect(v, { newline = "", indent = "" })
end

-- Закон за законом по зёрнам; первое нарушение — ошибкой с зерном и строкой повтора.
local function law(check)
  return function()
    for seed = SEED, SEED + COUNT - 1 do
      local why = check(seed)
      if why then
        error(
          ("зерно %d: %s\nповтор: MD_CALLOUTS_SEED=%d bin/check"):format(seed, why, seed),
          0
        )
      end
    end
  end
end

T["каждая верная запись #rrggbb — цвет вида; регистр не важен, разные записи — разные цвета"] = law(
  function(seed)
    local s = good(seed)
    local c, err = color_of(s)
    if c == nil then
      return ("верная запись %s — нет цвета у вида (отказ %s)"):format(
        show(s),
        show(err)
      )
    end
    local up, low = color_of(s:upper()), color_of(s:lower())
    if not vim.deep_equal(up, c) or not vim.deep_equal(low, c) then
      return ("%s, %s и %s — разные цвета"):format(
        show(s),
        show(s:upper()),
        show(s:lower())
      )
    end
    -- соседняя запись (другое число) — другой цвет
    local other = ("#%06x"):format((tonumber(s:sub(2), 16) + 1) % 0x1000000)
    if vim.deep_equal(color_of(other), c) then
      return ("%s и %s — один цвет"):format(show(s), show(other))
    end
  end
)

T["каждая неверная запись цвета — отказ с путём kinds.<символ>.color и значением"] = law(
  function(seed)
    -- предпосылка: верный цвет принят (иначе отказ — от «лишнего ключа color», а не от записи)
    local okc = good(seed)
    if color_of(okc) == nil then
      return ("верная запись %s — нет цвета у вида"):format(show(okc))
    end
    local s = bad(seed)
    local kinds, err = build(s)
    if kinds then
      return ("неверная запись %s принята: цвет %s"):format(
        show(s),
        show(kinds:get("!").color)
      )
    end
    local want = { path = { "kinds", "!", "color" }, value = s }
    local got = { path = err and err.path, value = err and err.value }
    if not vim.deep_equal(got, want) then
      return ("отказ на %s: %s, а не %s"):format(show(s), show(got), show(want))
    end
    if type(err.reason) ~= "string" or err.reason == "" then
      return ("отказ на %s без правила словами"):format(show(s))
    end
  end
)

return T
