-- Сценарий «вторая клетка после иконки в окне» (#5): видна там, где иконка не снята. Решение «снята ли» — одно,
-- `Reveal:shown` (#4); пробел следует за ним.
local M = {}

---Для строк `top`..`bot` (с 0) окна: показать или снять вторую клетку у каждого якоря с ней. Только текущее окно:
---метка одна на буфер, два окна одного буфера спорили бы о ней каждый кадр.
---@param ports {marks:md_callouts.MarkPort, view:md_callouts.ViewPort}
---@param options md_callouts.Options
---@param win integer
---@param buf integer
---@param top integer
---@param bot integer
---@hsl command
function M.run(ports, options, win, buf, top, bot)
  if not options.icon_space then
    return
  end
  local cursor_row, mode = ports.view.focus(win)
  if mode == nil then
    return
  end
  for row = top, bot do
    for _, anchor in ipairs(ports.marks.anchors(buf, row)) do
      if anchor.spaced then
        ports.marks.space(buf, row, anchor.end_col, not options.reveal:shown(row, cursor_row, mode))
      end
    end
  end
end

return M
