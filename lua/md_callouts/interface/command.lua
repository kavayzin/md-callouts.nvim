-- Команда пользователя :MdCallouts (#7): enable, disable, toggle — те же вызовы, что у договора К6; inspect —
-- разбор строки. Логики нет: решает домен, команда показывает. Сочетаний клавиш плагин не заводит.
local M = {}
local H = {}

local SUBS = { "disable", "enable", "inspect", "toggle" }

local REASONS = {
  code = "не выноска: строка внутри блока кода или HTML",
  not_item = "не выноска: строка не начинает пункт списка",
  no_gap = "не выноска: после маркера нет пробела",
  empty_item = "не выноска: пункт пуст",
  unknown_symbol = "не выноска: у символа %s нет вида",
  not_opened = "не выноска: пункт не начат этой строкой, она продолжает абзац",
}

---@param text string
---@hsl command
function H.fail(text)
  error("md_callouts: " .. text, 0)
end

---Текст разбора строки `lnum` (с 1): выноска или причина, раскраска, чужие метки.
---@param diagnosis md_callouts.Diagnosis
---@param others {id:integer, name:string|nil, count:integer}[]
---@param lnum integer
---@return string
---@hsl pure
function H.report(diagnosis, others, lnum)
  local lines = { ("md_callouts, строка %d"):format(lnum) }
  local painting, symbol = diagnosis.painting, diagnosis.symbol
  if painting and symbol then
    local kind = painting.kind
    lines[#lines + 1] = ("выноска: символ %s, вид %s, группа %s, иконка %s"):format(
      vim.inspect(symbol.text),
      kind.name,
      kind.group,
      kind.icon
    )
  elseif painting then
    lines[#lines + 1] = ("продолжение выноски: вид %s, группа %s"):format(
      painting.kind.name,
      painting.kind.group
    )
  else
    lines[#lines + 1] = REASONS[diagnosis.reason]:format(symbol and vim.inspect(symbol.text) or "")
  end
  if painting then
    lines[#lines + 1] = ("раскраска: байты %d–%d группой %s"):format(
      painting.color.col,
      painting.color.end_col,
      painting.kind.group
    )
  end
  local parts = {}
  for _, other in ipairs(others) do
    parts[#parts + 1] = ("%s: %d"):format(other.name or ("namespace №" .. other.id), other.count)
  end
  lines[#lines + 1] = #parts > 0 and ("чужие метки: " .. table.concat(parts, "; "))
    or "чужих меток нет"
  return table.concat(lines, "\n")
end

---@param api table  `enable`, `disable`, `status`, `inspect`, `neighbours` — выдаёт `interface/plugin`
---@param opts table  аргументы команды Neovim
---@hsl command
function H.run(api, opts)
  local sub = opts.args
  if not vim.tbl_contains(SUBS, sub) then
    H.fail(
      ("неизвестная подкоманда %q; есть: %s"):format(
        sub,
        table.concat(SUBS, ", ")
      )
    )
  end
  local status = api.status()
  if not status.configured then
    H.fail("сначала вызовите setup()")
  end
  if sub ~= "inspect" then
    if opts.range > 0 then
      H.fail(
        ("подкоманда %s не принимает диапазон строк"):format(sub)
      )
    end
    if sub == "toggle" then
      sub = status.enabled and "disable" or "enable"
    end
    api[sub]()
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  local row = opts.range > 0 and opts.line1 - 1 or vim.api.nvim_win_get_cursor(0)[1] - 1
  if row >= vim.api.nvim_buf_line_count(buf) then
    H.fail(("в буфере нет строки %d"):format(row + 1))
  end
  vim.api.nvim_echo(
    { { H.report(api.inspect(buf, row), api.neighbours(buf, row), row + 1) } },
    true,
    {}
  )
end

---Завести команду `:MdCallouts`; повторный вызов заменяет её.
---@param api table
---@hsl command
function M.register(api)
  vim.api.nvim_create_user_command("MdCallouts", function(opts)
    H.run(api, opts)
  end, {
    nargs = "?",
    range = true,
    desc = "md_callouts: enable, disable, toggle, inspect",
    complete = function(lead)
      return vim.tbl_filter(function(sub)
        return vim.startswith(sub, lead)
      end, SUBS)
    end,
  })
end

return M
