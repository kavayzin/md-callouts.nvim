-- Законы цвета вида на случайных строках (#6, критерий 1): каждая верная запись `#rrggbb` (любой регистр)
-- становится цветом группы вида, равным числу из записи; каждая неверная — отказ setup с текстом.
-- Генератор с зерном: MD_CALLOUTS_SEED задаёт первое зерно; зерно падения печатается и повторяет его.
-- Быстрый срез — 300 строк каждого рода, полный (bin/exam) — 5000.
local MiniTest = require("mini.test")
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      child.boot()
      child.lua([==[
        local gen = require("exam.gen")
        local HEX = "0123456789abcdefABCDEF"
        local NOT_HEX = { "g", "G", "z", "x", " ", "\t", "#", "-", ".", "é", "ｆ", "\0", "\n" }
        local NAMES = { "red", "Red", "RED", "white", "NONE", "fg", "bg", "Normal", "none" }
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
          if kind == 1 then -- длина 0..12, кроме 6
            local n = r.int(13) - 1
            if n == 6 then n = 3 end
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
        local function setup(color)
          return pcall(require("md_callouts").setup, {
            kinds = { ["!"] = { name = "Bang", icon = "B", color = color } },
          })
        end
        local function fg()
          return vim.api.nvim_get_hl(0, { name = "MdCalloutBang", link = false }).fg
        end
        _G.color_law = function(name, from, count)
          for seed = from, from + count - 1 do
            if name == "good" then
              local s = good(seed)
              local ok, err = setup(s)
              local want = tonumber(s:sub(2), 16)
              if not ok then
                return ("зерно %d: верная запись %s — отказ %s"):format(seed, vim.inspect(s), tostring(err))
              end
              if fg() ~= want then
                return ("зерно %d: запись %s, цвет группы %s, а не %s"):format(seed, vim.inspect(s), tostring(fg()), want)
              end
              local ok2 = setup(s:upper())
              if not ok2 or fg() ~= want then
                return ("зерно %d: %s и %s — разный цвет"):format(seed, vim.inspect(s), vim.inspect(s:upper()))
              end
            else
              local s = bad(seed)
              setup("#010203")
              local ok, err = setup(s)
              err = tostring(err)
              if ok then
                return ("зерно %d: неверная запись %s принята, цвет группы %s"):format(seed, vim.inspect(s), tostring(fg()))
              end
              for _, part in ipairs({ "md_callouts", "color", vim.inspect(s) }) do
                if not err:find(part, 1, true) then
                  return ("зерно %d: отказ на %s без %q в тексте: %s"):format(seed, vim.inspect(s), part, err)
                end
              end
              if fg() ~= 0x010203 then
                return ("зерно %d: отказ на %s, но цвет группы сменился: %s"):format(seed, vim.inspect(s), tostring(fg()))
              end
            end
          end
        end
      ]==])
    end,
    post_once = child.stop,
  },
})

local COUNT = exam.full and 5000 or 300
local SEED = tonumber(vim.env.MD_CALLOUTS_SEED or "") or 6000000

local function law(name)
  return function()
    MiniTest.expect.equality(child.lua_get([[type(require("md_callouts").setup)]]), "function")
    local err = child.lua("return _G.color_law(...)", { name, SEED, COUNT })
    if err ~= vim.NIL then
      local seed = err:match("зерно (%d+)")
      error(("%s\nповтор: MD_CALLOUTS_SEED=%s bin/check"):format(err, seed), 0)
    end
  end
end

T["каждая верная запись #rrggbb — цвет группы вида, регистр не важен"] =
  law("good")
T["каждая неверная запись цвета — отказ setup с текстом, прежний цвет цел"] =
  law("bad")

return T
