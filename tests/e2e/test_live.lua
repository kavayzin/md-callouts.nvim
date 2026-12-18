-- Э8. Живая сессия через настоящий ввод (child.type_keys → nvim_input): набрать выноску (простую,
-- составную, с косой), стереть символ, экранировать косую, вставить блок кода выше и убрать его.
-- После каждого шага — ячейки экрана: в первой ячейке записи символа иконка (или сам текст, если выноски нет),
-- остаток записи — пробелы (conceallevel 0), текст на прежних ячейках; ячейка иконки — в группе вида (атрибуты, находка Н10); метки буфера —
-- как раскраска того же текста с нуля, посчитанная вторым дочерним Neovim (находка Н1).
-- Снимок экрана для глаз — tests/screenshots (пишется на execute после GREEN и смотрится руками).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local probe = require("exam.probe")
local child, reference = exam.new(), exam.new()

local T = MiniTest.new_set({
  hooks = {
    post_case = function()
      child.assert_clean()
      reference.assert_clean()
    end,
    post_once = function()
      child.stop()
      reference.stop()
    end,
  },
})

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

-- Метки буфера приходят к раскраске того же текста с нуля (второй процесс) не позже SETTLE_MS.
local function marks()
  local want = reference.probe("render", child.api.nvim_buf_get_lines(0, 0, -1, false))
  local deadline = vim.uv.hrtime() + probe.SETTLE_MS * 1e6
  local got = child.probe("projection", 0)
  while not probe.same(got, want) and vim.uv.hrtime() < deadline do
    vim.uv.sleep(2)
    got = child.probe("projection", 0)
  end
  eq(got, want)
end

-- Атрибуты ячейки иконки строки lnum (байт col записи) равны ячейке виртуального текста с группой
-- вида: плагин «без цвета» или с чужой группой иконки не проходит.
local function icon_attr(lnum, col, group)
  local got = child.lua(
    [[
    local lnum, col, group = ...
    vim.cmd("redraw!")
    local p = vim.fn.screenpos(0, lnum, col + 1)
    local attr = vim.fn.screenattr(p.row, p.col)
    local b = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(b, 0, -1, false, { "x" })
    vim.api.nvim_buf_set_extmark(b, vim.api.nvim_create_namespace("exam_ref"), 0, 0,
      { virt_text = { { "x", group } }, virt_text_pos = "overlay" })
    local w = vim.api.nvim_open_win(b, false,
      { relative = "editor", row = 0, col = 0, width = 1, height = 1, style = "minimal" })
    vim.wo[w].winhighlight = "NormalFloat:Normal"
    vim.cmd("redraw!")
    local ref = vim.fn.screenattr(1, 1)
    vim.api.nvim_win_close(w, true)
    vim.api.nvim_buf_delete(b, { force = true })
    return { attr = attr, ref = ref }
  ]],
    { lnum, col, group }
  )
  eq(got.attr, got.ref)
end

T["набрать, стереть, экранировать, вставить и убрать блок кода — экран и метки следуют за вводом"] = function()
  child.boot(12, 40)
  reference.boot()
  local kinds = {
    ["!"] = { name = "Bang", icon = "✓" },
    ["?"] = { name = "Ask", icon = "🔥" },
    ["!!"] = { name = "BangBang", icon = "W" },
    ["+"] = { name = "Plus", icon = "S" },
  }
  child.setup({ kinds = kinds })
  reference.setup({ kinds = kinds })
  -- у каждого вида свой цвет: иконка чужой группой видна (находка Э-1 вердикта 7813791596)
  child.lua([[
    for i, g in ipairs({ "MdCalloutBang", "MdCalloutAsk", "MdCalloutBangBang", "MdCalloutPlus" }) do
      vim.api.nvim_set_hl(0, g, { fg = 0x102030 + i * 0x0b0a09, bg = 0xfedcba })
    end
  ]])
  child.cmd("enew | setfiletype markdown")

  -- набрать по знаку: «- !» уже выноска (символ в конце строки), дальше текст
  child.type_keys("i", "-", " ", "!")
  screen(1, 2, "✓")
  child.type_keys(" ", "к", "у", "п", "и", "т", "ь", "<Esc>")
  eq(line(1), "- ! купить")
  screen(1, 0, "- ✓ купить")
  icon_attr(1, 2, "MdCalloutBang")
  marks()

  -- второй знак символа: «!» → «!!» — другой вид, слово целиком; стереть его — снова «!»
  child.type_keys("gg0f!a!<Esc>")
  eq(line(1), "- !! купить")
  screen(1, 0, "- W  купить")
  icon_attr(1, 2, "MdCalloutBangBang")
  marks()
  child.type_keys("u")
  screen(1, 0, "- ✓ купить")

  -- иконка шириной 2: текст и пробел до него на месте
  child.type_keys("o", "- ? молоко", "<Esc>")
  screen(2, 0, "-🔥 молоко")
  icon_attr(2, 1, "MdCalloutAsk")
  marks()

  -- символ с косой: «\+» — выноска вида «+»
  child.type_keys("o", "- \\+ решено", "<Esc>")
  eq(line(3), "- \\+ решено")
  screen(3, 0, "- S  решено")
  icon_attr(3, 2, "MdCalloutPlus")
  marks()
  child.type_keys("dd")

  -- стереть символ — выноски нет, текст на месте
  child.type_keys("gg0f!x")
  eq(line(1), "-  купить")
  screen(1, 0, "-  купить")
  marks()
  child.type_keys("u")
  screen(1, 0, "- ✓ купить")

  -- экранировать косую перед символом — слово «\\!», такого вида нет
  child.type_keys("gg0f!i\\\\<Esc>")
  eq(line(1), "- \\\\! купить")
  screen(1, 0, "- \\\\! купить")
  marks()
  child.type_keys("u")
  screen(1, 0, "- ✓ купить")

  -- открывающая ``` выше — обе строки в коде, иконок нет; убрать — иконки вернулись
  child.type_keys("ggO```<Esc>")
  screen(2, 0, "- ! купить")
  screen(3, 0, "- ? молоко")
  marks()
  child.type_keys("ggdd")
  screen(1, 0, "- ✓ купить")
  screen(2, 0, "-🔥 молоко")
  marks()

  -- стереть строку целиком и вернуть: мусора нет
  child.type_keys("ggdd")
  screen(1, 0, "-🔥 молоко")
  child.type_keys("P")
  screen(1, 0, "- ✓ купить")
  screen(2, 0, "-🔥 молоко")
  marks()
end

return T
