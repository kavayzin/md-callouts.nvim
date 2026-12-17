-- Двойники ответов домена для integration: домен — часть A, сценарий видит его через `require`.
-- Подмена — таблицы значений в `package.loaded`, только на время теста; `lua/` ничего не знает.
local M = {}

local SUBSTITUTED = {
  "md_callouts.domain.snapshot",
  "md_callouts.domain.symbol",
  "md_callouts.domain.layout",
  "md_callouts.domain.painting",
  "md_callouts.application.paint_buffer",
  "md_callouts.application.draw_line",
}

local saved

-- Раскраска строки вида "- <слово> текст": якорь на слове, цвет от маркера до конца.
local function painting(line, kinds)
  local word_at, word = line:match("^%- ()(%S+)")
  if not word_at or not kinds[word] then
    return nil
  end
  return {
    kind = kinds[word],
    color = { col = 0, end_col = #line },
    anchor = { col = word_at - 1, end_col = word_at - 1 + #word },
  }
end

local snapshot_of
function snapshot_of(lines, kinds, calls)
  local paintings = {}
  for i, line in ipairs(lines) do
    paintings[i - 1] = painting(line, kinds)
  end
  local snap = { count = #lines }
  function snap:painting(row)
    return paintings[row]
  end
  function snap:line_count()
    return snap.count
  end
  -- Ответ rescan: текст перечитывается целиком, `dirty` — по правилу П-6 (first..last_new вместе с last_new).
  function snap:rescan(edit, line_count, line_at)
    local fresh = {}
    for row = 0, line_count - 1 do
      fresh[row + 1] = line_at(row)
    end
    calls.rescan[#calls.rescan + 1] = edit
    return snapshot_of(fresh, kinds, calls),
      { first = edit.first, last = math.min(edit.last_new + 1, line_count) }
  end
  return snap
end

-- Подменяет домен; `calls` копит обращения сценариев к нему. `kinds` — таблица «символ → вид».
function M.install(kinds)
  saved = {}
  for _, name in ipairs(SUBSTITUTED) do
    saved[name] = package.loaded[name]
  end
  local calls = { rescan = {}, icon = {}, gap = {} }
  local snapshot = {
    scan = function(lines)
      return snapshot_of(lines, kinds, calls)
    end,
  }
  package.loaded["md_callouts.domain.snapshot"] = snapshot
  package.loaded["md_callouts.domain.symbol"] = {
    read = function(line, col)
      local word = line:match("^%S+", col + 1)
      if not word then
        return nil
      end
      local units = {}
      for i = 0, #word - 1 do
        units[#units + 1] = { col = col + i, end_col = col + i + 1 }
      end
      return {
        text = word,
        col = col,
        end_col = col + #word,
        units = function()
          return units
        end,
      }
    end,
  }
  package.loaded["md_callouts.domain.layout"] = {
    gap = function(line, col)
      calls.gap[#calls.gap + 1] = { line = line, col = col }
      return { col = col - 1, end_col = col }
    end,
    icon = function(slots, icon, icon_cells, after)
      calls.icon[#calls.icon + 1] =
        { slots = slots, icon = icon, icon_cells = icon_cells, after = after }
      local cells = 0
      for _, slot in ipairs(slots) do
        cells = cells + slot.cells
      end
      return {
        {
          col = slots[1].col,
          end_col = slots[#slots].end_col,
          text = icon .. cells,
          is_icon = true,
        },
      }
    end,
  }
  package.loaded["md_callouts.domain.painting"] = {
    after = function()
      return 1
    end,
  }
  package.loaded["md_callouts.application.paint_buffer"] = nil
  package.loaded["md_callouts.application.draw_line"] = nil
  return {
    calls = calls,
  }
end

-- Набор видов как значение домена: только `get`, который нужен сценарию рисования.
function M.kinds(by_symbol)
  return {
    get = function(_, symbol)
      return by_symbol[symbol]
    end,
  }
end

function M.restore()
  for _, name in ipairs(SUBSTITUTED) do
    package.loaded[name] = saved[name]
  end
end

return M
