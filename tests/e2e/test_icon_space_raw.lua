-- Пробел после иконки (#5) там, где иконка снята. Зависит от #4: на строке курсора и в режиме вставки
-- виден исходный символ, и сдвига текста нет — строка экрана та же, что без плагина (цвет не в счёт).
-- На прочих строках выносок в это время — ровно 2 клетки между иконкой и текстом. Файл зеленеет,
-- когда сделаны #2, #4 и #5; режимы — умолчание #4 (вставка).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local S = require("e2e.icon_space")
local child = S.child()

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

local DOC = { "- !! alpha", "", "- ! beta", "", "- \\+ gamma", "", "конец" }
local KINDS = {
  ["!!"] = { name = "Twice", icon = "🔥" },
  ["!"] = { name = "Bang", icon = "✓" },
  ["+"] = { name = "Plus", icon = "✓" },
}
local ROWS = {
  { lnum = 1, t = 5, icon = "🔥" },
  { lnum = 3, t = 4, icon = "✓" },
  { lnum = 5, t = 5, icon = "✓" },
}

-- Строки экрана для строк буфера 1, 3, 5 (только знаки). С want — ждёт до 500 мс, пока строки
-- want (список { индекс, строка экрана }) не станут такими: условие, а не время.
local function raw_rows(want)
  return child.lua(
    [[
    local want = ...
    local out
    vim.wait(want and 500 or 0, function()
      vim.cmd("redraw!")
      out = {}
      for _, l in ipairs({ 1, 3, 5 }) do
        out[#out + 1] = icon_space.row_text(vim.fn.screenpos(0, l, 1).row)
      end
      for _, w in ipairs(want or {}) do
        local k, row = w[1], w[2]
        if out[k] ~= row then
          return false
        end
      end
      return true
    end, 5)
    return out
  ]],
    { want or false }
  )
end

local function boot()
  child.boot(12, 40)
  child.edit(DOC)
  child.api.nvim_win_set_cursor(0, { 7, 0 })
  local before = raw_rows()
  child.setup_space(KINDS, true)
  return before
end

T["на строке курсора исходный символ и нет сдвига, на прочих — ровно 2 клетки"] = function()
  local before = boot()
  for i, r in ipairs(ROWS) do
    child.api.nvim_win_set_cursor(0, { r.lnum, 0 })
    -- сначала то, что добавляет #5 (2 клетки на прочих строках), затем снятие на строке курсора (#4):
    -- на ядре без #5 кейс падает по «клеток 1», а не по отсутствию #4
    local others = vim.tbl_filter(function(o)
      return o.lnum ~= r.lnum
    end, ROWS)
    local res = child.lua("return icon_space.settle(...)", { others, 2 })
    for k, o in ipairs(others) do
      local what = ("курсор на %d, строка %d"):format(r.lnum, o.lnum)
      eq(S.report(what, res[k], o.icon, 2), S.expected(what, o.icon, 2))
    end
    eq(
      { line = r.lnum, screen = raw_rows({ { i, before[i] } })[i] },
      { line = r.lnum, screen = before[i] }
    )
  end
end

T["в режиме вставки исходные символы и нет сдвига, после Esc — снова ровно 2 клетки"] = function()
  local before = boot()
  child.api.nvim_win_set_cursor(0, { 7, 0 })
  -- предпосылка #5 до вставки: 2 клетки (на ядре без #5 кейс падает здесь, а не на снятии #4)
  local pre = child.lua("return icon_space.settle(...)", { ROWS, 2 })
  for i, r in ipairs(ROWS) do
    local what = "до вставки, строка " .. r.lnum
    eq(S.report(what, pre[i], r.icon, 2), S.expected(what, r.icon, 2))
  end
  child.type_keys("A")
  eq(child.api.nvim_get_mode().mode, "i")
  local all = {}
  for i, row in ipairs(before) do
    all[i] = { i, row }
  end
  eq(raw_rows(all), before)
  child.type_keys("<Esc>")
  local res = child.lua("return icon_space.settle(...)", { ROWS, 2 })
  for i, r in ipairs(ROWS) do
    local what = "после Esc, строка " .. r.lnum
    eq(S.report(what, res[i], r.icon, 2), S.expected(what, r.icon, 2))
  end
end

return T
