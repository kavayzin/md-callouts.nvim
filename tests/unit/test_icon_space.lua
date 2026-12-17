-- Настройка icon_space: значение домена и число клеток после иконки (#5).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local Options = require("md_callouts.domain.options")
local Painting = require("md_callouts.domain.painting")

local T = MiniTest.new_set()

T["по умолчанию выключено, true включает, число клеток после иконки — 1 и 2"] = function()
  eq(Options.new({}).icon_space, false)
  eq(Options.new({ icon_space = true }).icon_space, true)
  eq({ Painting.after(false), Painting.after(true) }, { 1, 2 })
end

T["не булево значение — отказ с путём icon_space"] = function()
  local options, refusal = Options.new({ icon_space = "yes" })
  eq(options, nil)
  eq(refusal.path, { "icon_space" })
end

return T
