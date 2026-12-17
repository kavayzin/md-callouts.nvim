-- Окружение тестов: этот плагин и mini.test из .deps (bin/deps). Запуск — bin/check.
-- Дочерний Neovim для e2e стартует с этим же файлом (MiniTest.new_child_neovim).
local root = vim.fn.getcwd()
vim.opt.runtimepath:prepend(root .. "/.deps/mini.test")
vim.opt.runtimepath:prepend(root)
-- Общие средства экзамена (tests/exam/*.lua): require("exam.<модуль>").
package.path = root .. "/tests/?.lua;" .. package.path
vim.o.swapfile = false
require("mini.test").setup()
