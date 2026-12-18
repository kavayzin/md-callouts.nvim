-- Дочерний Neovim экзамена: чистый старт с tests/init.lua, плагин через публичный setup.
-- Версия Neovim дочернего процесса — та же, что у родителя (v:progpath): bin/check и bin/exam гоняют
-- e2e дважды — под Neovim 0.13.0 и под 0.12.7 друга. Дочерний Neovim другой версии под этим
-- родителем взял бы чужой $VIMRUNTIME (опыт research: 0.12.7 под 0.13 не грузит vim.treesitter).
local MiniTest = require("mini.test")

local M = {}

-- Полный экзамен (bin/exam) или быстрый срез (bin/check).
M.full = vim.env.MD_CALLOUTS_EXAM == "full"
M.version = vim.version()

function M.new()
  local child = MiniTest.new_child_neovim()
  function child.boot(lines, columns)
    child.restart({ "-u", "tests/init.lua" })
    child.o.lines, child.o.columns = lines or 24, columns or 80
    -- К2: обёртки сообщений — до загрузки плагина (находка Э-4)
    child.lua("require('exam.probe').watch_messages(); require('exam.probe').clear_errors()")
  end
  -- setup с видами экзамена (tests/exam/probe.lua) поверх opts.
  function child.setup(opts)
    child.lua(
      [[
      local opts = ...
      opts.kinds = vim.tbl_extend("force", require("exam.probe").KINDS, opts.kinds or {})
      opts.reveal = opts.reveal or { cursor_line = false, modes = {} } -- экзамен #2 проверяет иконку, а не снятие (#4)
      require("md_callouts").setup(opts)
    ]],
      { opts or {} }
    )
  end
  -- setup с видами экзамена один раз на сессию — внутри кейса, чтобы его отказ ронял кейс, а не хук.
  function child.ensure_setup()
    if not child.lua_get("_G.__exam_ready == true") then
      child.setup()
      child.lua("_G.__exam_ready = true")
    end
  end
  function child.probe(fn, ...)
    return child.lua("return require('exam.probe')." .. fn .. "(...)", { ... })
  end
  -- К2 (находки Н9, Э-4): ошибки и предупреждения дочернего Neovim — :messages, nvim_echo и
  -- vim.notify из кода плагина, v:errmsg — роняют кейс (исключения — probe.RUNTIME_NOISE).
  function child.assert_clean()
    if not child.is_running() then
      return
    end
    local errs = child.lua("return require('exam.probe').errors()")
    if #errs > 0 then
      child.lua("require('exam.probe').clear_errors()")
      error("ошибки дочернего Neovim:\n" .. table.concat(errs, "\n"), 0)
    end
  end
  return child
end

-- Хуки набора тестов: boot — когда поднимать дочерний Neovim ("once" или "case"); после каждого
-- кейса — сверка ошибок дочернего Neovim; в конце — остановка.
function M.hooks(child, boot, extra)
  local h = {
    post_case = function()
      child.assert_clean()
    end,
    post_once = child.stop,
  }
  if boot == "once" then
    h.pre_once = function()
      child.boot()
      if extra then
        extra()
      end
    end
  elseif boot == "case" then
    h.pre_case = function()
      child.boot()
    end
  end
  return h
end

-- Ошибка с первыми расхождениями.
function M.fail_if(fails, what)
  if #fails > 0 then
    error(
      ("%s: %d расхождений, первые:\n\n%s"):format(
        what,
        #fails,
        table.concat(fails, "\n\n")
      ),
      0
    )
  end
end

return M
