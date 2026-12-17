-- Общие средства unit-тестов домена: набор видов экзамена, проекция снимка в строках экзамена, сравнение
-- с зерном в сообщении. Домен чистый: Neovim здесь нужен только тесту, не коду под тестом.
local Kinds = require("md_callouts.domain.kinds")
local Snapshot = require("md_callouts.domain.snapshot")
local probe = require("exam.probe")

local M = {}

-- Виды экзамена (tests/exam/probe.lua): семь по умолчанию, остальные — свои имя и иконка.
function M.kinds()
  local overrides = {}
  for symbol, kind in pairs(probe.KINDS) do
    overrides[symbol] = { name = kind.name, icon = kind.icon }
  end
  return assert(Kinds.build(overrides))
end

-- Проекция снимка в записях экзамена: "S:строка:с:до" — якорь символа, "C:строка:с:до:символ" — цвет.
function M.projection(snapshot)
  local out = {}
  for row = 0, snapshot:line_count() - 1 do
    local painting = snapshot:painting(row)
    if painting then
      if painting.anchor then
        out[#out + 1] = ("S:%d:%d:%d"):format(row, painting.anchor.col, painting.anchor.end_col)
      end
      out[#out + 1] = ("C:%d:%d:%d:%s"):format(
        row,
        painting.color.col,
        painting.color.end_col,
        painting.kind.symbol
      )
    end
  end
  table.sort(out)
  return out
end

-- Проекция разбора документа с нуля.
function M.render(lines, kinds)
  return M.projection(Snapshot.scan(lines, kinds))
end

-- Ответ эталона по записи фикстуры → ожидаемая проекция.
function M.expected(record, lines)
  return probe.expected(probe.decode(record), lines)
end

-- Сравнение с зерном в сообщении: упавший случай воспроизводится по номеру.
function M.same(label, got, want)
  if not vim.deep_equal(got, want) then
    error(
      ("%s\nполучено: %s\nожидалось: %s"):format(
        label,
        vim.inspect(got, { newline = " ", indent = "" }),
        vim.inspect(want, { newline = " ", indent = "" })
      ),
      0
    )
  end
end

return M
