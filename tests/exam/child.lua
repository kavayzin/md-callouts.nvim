-- Дочерний Neovim экзамена: чистый старт с tests/init.lua, плагин через публичный setup.
local MiniTest = require("mini.test")

local M = {}

-- Полный экзамен (bin/exam) или быстрый срез (bin/check).
M.full = vim.env.MD_CALLOUTS_EXAM == "full"

function M.new()
  local child = MiniTest.new_child_neovim()
  function child.boot(lines, columns)
    child.restart({ "-u", "tests/init.lua" })
    child.o.lines, child.o.columns = lines or 24, columns or 80
  end
  -- setup с видами экзамена (tests/exam/probe.lua) поверх opts.
  function child.setup(opts)
    child.lua(
      [[
      local opts = ...
      opts.kinds = vim.tbl_extend("force", require("exam.probe").KINDS, opts.kinds or {})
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
  return child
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
