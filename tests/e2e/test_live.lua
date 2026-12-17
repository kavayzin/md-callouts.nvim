-- Э8. Живая сессия через настоящий ввод (child.type_keys → nvim_input): набрать выноску, стереть
-- символ, экранировать, вставить блок кода выше и убрать его. После каждого шага — ячейки экрана:
-- на месте символа иконка (или сам символ, если выноски нет), текст на прежних ячейках.
-- Снимок экрана для глаз — tests/screenshots (пишется на execute после GREEN и смотрится руками).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local child = require("exam.child").new()
local probe = require("exam.probe")

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

-- Ячейки экранной строки буферной строки lnum, начиная с ячейки байта col (с 0), — n штук.
local function cells(lnum, col, n)
  return child.lua(
    [[
    local lnum, col, n = ...
    vim.cmd("redraw!")
    local p = vim.fn.screenpos(0, lnum, col + 1)
    local s = {}
    for c = p.col, p.col + n - 1 do s[#s + 1] = vim.fn.screenstring(p.row, c) end
    return table.concat(s)
  ]],
    { lnum, col, n }
  )
end

-- Экран обязан прийти к want не позже задержки сходимости К5 (SETTLE_MS) после ввода. Ждёт
-- родитель: между запросами дочерний Neovim простаивает в своём цикле, как у пользователя
-- (vim.wait внутри запроса в режиме вставки не даёт сработать vim.schedule — опыт research #2).
local function screen(lnum, col, want)
  local n = vim.fn.strdisplaywidth(want)
  local deadline = vim.uv.hrtime() + probe.SETTLE_MS * 1e6
  local got = cells(lnum, col, n)
  while got ~= want and vim.uv.hrtime() < deadline do
    vim.uv.sleep(2)
    got = cells(lnum, col, n)
  end
  eq(got, want)
end

local function line(lnum)
  return child.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1]
end

T["набрать, стереть, экранировать, вставить и убрать блок кода — экран следует за вводом"] = function()
  child.boot(12, 40)
  child.setup({
    kinds = { ["!"] = { name = "Bang", icon = "✓" }, ["?"] = { name = "Ask", icon = "🔥" } },
  })
  child.cmd("enew | setfiletype markdown")

  -- набрать по знаку: «- !» уже выноска (символ в конце строки), дальше текст
  child.type_keys("i", "-", " ", "!")
  screen(1, 2, "✓")
  child.type_keys(" ", "к", "у", "п", "и", "т", "ь", "<Esc>")
  eq(line(1), "- ! купить")
  screen(1, 0, "- ✓ купить")

  -- иконка шириной 2: текст и пробел до него на месте
  child.type_keys("o", "- ? молоко", "<Esc>")
  screen(2, 0, "-🔥 молоко")

  -- стереть символ — выноски нет, текст на месте
  child.type_keys("gg0f!x")
  eq(line(1), "-  купить")
  screen(1, 0, "-  купить")
  child.type_keys("u")
  screen(1, 0, "- ✓ купить")

  -- экранировать символ — не выноска
  child.type_keys("gg0f!i\\<Esc>")
  eq(line(1), "- \\! купить")
  screen(1, 0, "- \\! купить")
  child.type_keys("u")
  screen(1, 0, "- ✓ купить")

  -- открывающая ``` выше — обе строки в коде, иконок нет; убрать — иконки вернулись
  child.type_keys("ggO```<Esc>")
  screen(2, 0, "- ! купить")
  screen(3, 0, "- ? молоко")
  child.type_keys("ggdd")
  screen(1, 0, "- ✓ купить")
  screen(2, 0, "-🔥 молоко")

  -- стереть строку целиком и вернуть: мусора нет
  child.type_keys("ggdd")
  screen(1, 0, "-🔥 молоко")
  child.type_keys("P")
  screen(1, 0, "- ✓ купить")
  screen(2, 0, "-🔥 молоко")
end

return T
