-- Грамматика выноски (#2, критерии 1 и 2): примеры «выноска / не выноска», каждый сверен с эталоном
-- CommonMark (tests/exam/cases.lua). Видны только строки иконок и метки вне договора.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local child = require("exam.child").new()
local cases = require("exam.cases")

local T = MiniTest.new_set({
  hooks = {
    pre_once = function()
      child.boot()
    end,
    post_once = child.stop,
  },
})

local function icon_rows(projection)
  local rows = {}
  for _, s in ipairs(projection) do
    local kind, row = s:match("^(%u):([^:]+)")
    if kind == "I" then
      rows[#rows + 1] = tonumber(row) + 1
    elseif kind == "X" then
      rows[#rows + 1] = s
    end
  end
  return rows
end

for _, c in ipairs(cases) do
  T[c[3] .. ": " .. table.concat(c[1], "⏎")] = function()
    child.ensure_setup()
    eq(icon_rows(child.probe("render", c[1])), c[2])
  end
end

return T
