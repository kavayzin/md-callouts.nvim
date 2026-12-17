-- Окружение тестов: этот плагин и mini.test из .deps (bin/deps). Запуск — bin/check.
-- Дочерний Neovim для e2e стартует с этим же файлом (MiniTest.new_child_neovim).
local root = vim.fn.getcwd()
vim.opt.runtimepath:prepend(root .. "/.deps/mini.test")
vim.opt.runtimepath:prepend(root)
vim.o.swapfile = false
require("mini.test").setup()
