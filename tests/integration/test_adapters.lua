-- Адаптеры портов в дочернем Neovim: метки в своём namespace, ширины окна, покрытие на экране, группы
-- подсветки, подписка на правки. Домен здесь не участвует (покрытия и раскраски — значения теста).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ "-u", "tests/init.lua", "--noplugin", "-i", "NONE" })
      child.o.lines, child.o.columns = 10, 40
    end,
    post_case = function()
      child.stop()
    end,
  },
})

local function lines(list)
  child.api.nvim_buf_set_lines(0, 0, -1, false, list)
end

-- Раскраска-значение: вид с группой, цвет по всей строке, якорь на записи символа.
local PAINT = [[
  local function paint(group, line, col, end_col)
    return { kind = { group = group }, color = { col = 0, end_col = #line }, anchor = { col = col, end_col = end_col } }
  end
]]

T["метки: цвет и якорь в своём namespace, чужие метки целы, якорь читается из меток"] = function()
  lines({ "- ! a", "- ? b", "text" })
  local res = child.lua(PAINT .. [[
    local api = vim.api
    local other = api.nvim_create_namespace("other")
    api.nvim_buf_set_extmark(0, other, 0, 0, { end_col = 2, hl_group = "Comment" })
    local marks = require("md_callouts.infrastructure.marks").new()
    marks.replace(0, 0, 3, { [0] = paint("MdCalloutBang", "- ! a", 2, 3), [1] = paint("MdCalloutAsk", "- ? b", 2, 3) })
    local ours = api.nvim_buf_get_extmarks(0, api.nvim_get_namespaces().md_callouts, 0, -1, { details = true })
    local flat = {}
    for _, m in ipairs(ours) do
      flat[#flat + 1] = { m[2], m[3], m[4].end_col, m[4].hl_group, m[4].priority, m[4].virt_text ~= nil }
    end
    local anchors = { marks.anchors(0, 0), marks.anchors(0, 2) }
    marks.replace(0, 0, 1, {})
    local after = #api.nvim_buf_get_extmarks(0, api.nvim_get_namespaces().md_callouts, 0, -1, {})
    marks.clear(0)
    return {
      flat = flat, anchors = anchors, after_replace = after,
      after_clear = #api.nvim_buf_get_extmarks(0, api.nvim_get_namespaces().md_callouts, 0, -1, {}),
      others = #api.nvim_buf_get_extmarks(0, other, 0, -1, {}),
    }
  ]])
  eq(res.flat, {
    { 0, 0, 5, "MdCalloutBang", 90, false },
    { 0, 2, 3, vim.NIL, vim.NIL, false },
    { 1, 0, 5, "MdCalloutAsk", 90, false },
    { 1, 2, 3, vim.NIL, vim.NIL, false },
  })
  eq(res.anchors, { { { col = 2, end_col = 3, marker = 0 } }, {} })
  eq({ res.after_replace, res.after_clear, res.others }, { 2, 0, 1 })
end

T["метки: строка разорвана между маркером и символом, пересчёта ещё не было — marker у самого якоря"] = function()
  lines({ "- ! a" })
  local res = child.lua(PAINT .. [[
    local marks = require("md_callouts.infrastructure.marks").new()
    marks.replace(0, 0, 1, { [0] = paint("MdCalloutBang", "- ! a", 2, 3) })
    vim.api.nvim_buf_set_text(0, 0, 1, 0, 1, { "", "" })
    return { marks.anchors(0, 0), marks.anchors(0, 1) }
  ]])
  eq(res, { {}, { { col = 1, end_col = 2, marker = 1 } } })
end

T["метки: replace до конца буфера чистит и метки ниже последней строки"] = function()
  lines({ "- ! a", "- ! b", "- ! c" })
  local res = child.lua(PAINT .. [[
    local api = vim.api
    local marks = require("md_callouts.infrastructure.marks").new()
    marks.replace(0, 0, 3, { [2] = paint("MdCalloutBang", "- ! c", 2, 3) })
    api.nvim_buf_set_lines(0, 1, 3, false, {})
    marks.replace(0, 1, 2, {})
    return #api.nvim_buf_get_extmarks(0, api.nvim_get_namespaces().md_callouts, 0, -1, {})
  ]])
  eq(res, 0)
end

-- Ширины окна: скрытие задаёт чужая метка с `conceal` на байте 2 (`\` записи `\+`); cchar — по случаю.
local WIDTHS = [[
  local real = require("md_callouts.infrastructure.view").new()
  local win = vim.api.nvim_get_current_win()
  local view = {
    cells = function(w, ...) return real.cells(w == 0 and win or w, ...) end,
  }
  local other = vim.api.nvim_create_namespace("other")
  local function hide(cchar)
    vim.api.nvim_buf_clear_namespace(0, other, 0, -1)
    vim.api.nvim_buf_set_extmark(0, other, 0, 2, { end_col = 3, conceal = cchar })
  end
  local function widths(level, cursor_row, cocu)
    vim.wo.conceallevel, vim.wo.concealcursor = level, cocu or ""
    vim.api.nvim_win_set_cursor(0, { cursor_row, 0 })
    return { view.cells(0, 0, 2, 3), view.cells(0, 0, 3, 4), view.cells(0, 0, 1, 2) }
  end
  hide("")
]]

T["окно: скрытый знак — при conceallevel 0 не скрыт, 1 одна клетка, 2 клетка только с cchar, 3 ноль"] = function()
  lines({ "- \\+ a", "x" })
  local res = child.lua(WIDTHS .. [[
    local plain = { widths(0, 2), widths(1, 2), widths(2, 2), widths(3, 2) }
    hide("c")
    return { plain, { widths(1, 2), widths(2, 2), widths(3, 2) } }
  ]])
  -- ячейки: байт 2 (`\`), байт 3 (`+`), байт 1 (пробел зазора)
  eq(res[1], { { 1, 1, 1 }, { 1, 1, 1 }, { 0, 1, 1 }, { 0, 1, 1 } })
  eq(res[2], { { 1, 1, 1 }, { 1, 1, 1 }, { 0, 1, 1 } })
end

T["окно: серия подряд скрытых знаков — одна клетка"] = function()
  lines({ "- \\\\+ a", "x" })
  local res = child.lua(WIDTHS .. [[
    vim.api.nvim_buf_set_extmark(0, other, 0, 2, { end_col = 4, conceal = "" })
    vim.wo.conceallevel = 1
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    return { view.cells(0, 0, 2, 4), view.cells(0, 0, 2, 5) }
  ]])
  eq(res, { 1, 2 })
end

T["окно: захват tree-sitter с conceal скрывает знак, как чужая метка"] = function()
  lines({ "- \\+ a", "x" })
  local res = child.lua([[
    vim.treesitter.query.set("markdown_inline", "highlights", '((backslash_escape) @string.escape (#set! conceal ""))')
    vim.bo.filetype = "markdown"
    vim.treesitter.start(0, "markdown")
    vim.treesitter.get_parser(0):parse(true)
    local win = vim.api.nvim_get_current_win()
    local view = require("md_callouts.infrastructure.view").new()
    vim.wo.conceallevel = 1
    vim.api.nvim_win_set_cursor(win, { 2, 0 })
    local one = view.cells(win, 0, 2, 3)
    vim.wo.conceallevel = 3
    return { one, view.cells(win, 0, 2, 3), view.cells(win, 0, 3, 4) }
  ]])
  -- узел backslash_escape — оба байта `\\+`: скрыта вся запись
  eq(res, { 1, 0, 0 })
end

T["окно: строка курсора не скрывает при пустом concealcursor и скрывает, когда режим в нём; соседнее окно скрывает"] = function()
  lines({ "- \\+ a", "x" })
  local res = child.lua(WIDTHS .. [[
    hide("")
    local on_cursor = widths(3, 1, "")
    local with_cocu = widths(3, 1, "n")
    vim.cmd("vsplit")
    local other = vim.api.nvim_get_current_win()
    vim.cmd("wincmd p")
    vim.wo[other].conceallevel = 3
    local first = view.cells(other, 0, 2, 3)
    vim.api.nvim_win_set_cursor(other, { 1, 0 })
    return { on_cursor = on_cursor, with_cocu = with_cocu, other = first, other_cursor_line = view.cells(other, 0, 2, 3) }
  ]])
  eq(res.on_cursor, { 1, 1, 1 })
  eq(res.with_cocu, { 0, 1, 1 })
  eq({ res.other, res.other_cursor_line }, { 0, 0 })
end

T["окно: таб считается по столбцу, широкая иконка — две ячейки"] = function()
  lines({ "-\t! a" })
  local res = child.lua([[
    vim.bo.tabstop = 4
    local view = require("md_callouts.infrastructure.view").new()
    return { view.cells(0, 0, 1, 2), view.icon_cells("x"), view.icon_cells("🔥") }
  ]])
  eq(res, { 3, 1, 2 })
end

T["окно: hides — скрытие без следа: conceallevel 2 и 3, строка курсора и выделение — по concealcursor, 1 — нет"] = function()
  lines({ "- -> a", "- -> b", "x" })
  local res = child.lua([[
    local view = require("md_callouts.infrastructure.view").new()
    local win = vim.api.nvim_get_current_win()
    local out = {}
    vim.api.nvim_win_set_cursor(win, { 3, 0 })
    for level = 0, 3 do
      vim.wo.conceallevel = level
      out[#out + 1] = view.hides(win, 0)
    end
    vim.api.nvim_win_set_cursor(win, { 1, 0 })
    out.cursor = { view.hides(win, 0), view.hides(win, 1) }
    vim.wo.concealcursor = "n"
    out.cursor_n = view.hides(win, 0)
    vim.cmd("normal! Vj")
    out.visual = { view.hides(win, 0), view.hides(win, 1), view.hides(win, 2) }
    vim.wo.concealcursor = "nv"
    out.visual_v = { view.hides(win, 0), view.hides(win, 1) }
    return { levels = { out[1], out[2], out[3], out[4] }, cursor = out.cursor, cursor_n = out.cursor_n,
      visual = out.visual, visual_v = out.visual_v }
  ]])
  eq(res, {
    levels = { false, false, true, true },
    cursor = { false, true },
    cursor_n = true,
    visual = { false, false, true },
    visual_v = { true, true },
  })
end

T["холст: покрытие без текста скрывает свои байты при conceallevel 2; ширины окна этим не меняются"] = function()
  lines({ "- <-> a", "x" })
  local res = child.lua([[
    local canvas = require("md_callouts.infrastructure.canvas").new()
    local view = require("md_callouts.infrastructure.view").new()
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    local cells = {}
    require("md_callouts.infrastructure.provider").start(function(win, buf, row)
      if row == 0 then
        canvas.cover(win, buf, row, { col = 2, end_col = 3, text = "B" }, "MdCalloutBang")
        canvas.cover(win, buf, row, { col = 3, end_col = 5 }, "MdCalloutBang")
        cells[#cells + 1] = view.cells(win, row, 2, 5)
      end
    end)
    local out = {}
    for _, level in ipairs({ 0, 2, 3 }) do
      vim.wo.conceallevel = level
      vim.cmd("redraw!")
      local t = {}
      for c = 1, 10 do t[c] = vim.fn.screenstring(1, c) end
      out[#out + 1] = table.concat(t)
    end
    return { out, cells[#cells], vim.wo.conceallevel }
  ]])
  eq(res, { { "- B-> a   ", "- B a     ", "- B a     " }, 3, 3 })
end

T["холст: покрытие рисуется поверх ячеек в группе, таб — по столбцу окна, текст не сдвинут"] = function()
  lines({ "- ! text", "-\t! text" })
  child.lua([[
    vim.bo.tabstop = 4
    vim.api.nvim_set_hl(0, "MdCalloutBang", { fg = 0xff0000 })
    local canvas = require("md_callouts.infrastructure.canvas").new()
    require("md_callouts.infrastructure.provider").start(function(win, buf, row)
      if row == 0 then
        canvas.cover(win, buf, row, { col = 1, end_col = 3, text = " B" }, "MdCalloutBang")
      else
        canvas.cover(win, buf, row, { col = 1, end_col = 2, text = "  " }, "MdCalloutBang")
        canvas.cover(win, buf, row, { col = 2, end_col = 3, text = "B" }, "MdCalloutBang")
      end
    end)
    vim.cmd("redraw!")
  ]])
  local function row_text(r)
    return child.lua_get(([[(function()
      local t = {}
      for c = 1, 12 do t[#t + 1] = vim.fn.screenstring(%d, c) end
      return table.concat(t)
    end)()]]):format(r))
  end
  eq(row_text(1), "- B text    ")
  eq(row_text(2), "-   B text  ")
  -- рисование не оставляет постоянных меток
  eq(child.lua_get([[#vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, {})]]), 0)
  child.lua([[require("md_callouts.infrastructure.provider").stop(); vim.cmd("redraw!")]])
  eq(row_text(1), "- ! text    ")
end

T["группы видов: default-связь с темой, тема пользователя сильнее, ColorScheme возвращает группы"] = function()
  local res = child.lua([[
    vim.api.nvim_set_hl(0, "MdCalloutBang", { fg = 0x123456 })
    local kind = function(symbol, name, theme)
      return { symbol = symbol, name = name, group = "MdCallout" .. name, theme = theme }
    end
    local by = { ["!"] = kind("!", "Bang", "Special"), ["?"] = kind("?", "Ask", "Question") }
    local kinds = {
      symbols = function() return { "!", "?" } end,
      get = function(_, s) return by[s] end,
    }
    require("md_callouts.infrastructure.highlights").define(kinds)
    local out = {
      bang = vim.api.nvim_get_hl(0, { name = "MdCalloutBang" }).fg,
      ask = vim.api.nvim_get_hl(0, { name = "MdCalloutAsk" }).link,
    }
    vim.cmd("highlight clear")
    vim.cmd("doautocmd ColorScheme")
    out.back = vim.api.nvim_get_hl(0, { name = "MdCalloutAsk" }).link
    return out
  ]])
  eq(res, { bang = 0x123456, ask = "Question", back = "Question" })
end

-- Подписка: правки за такт сливаются в одну, вызов — после такта; `:e!` и новое поколение.
local WATCH = [[
  -- Edit — домен части A: двойник по закону слияния (две правки такта — одна, покрывающая обе)
  local Edit = {}
  Edit.__index = Edit
  function Edit.new(first, last_old, last_new)
    return setmetatable({ first = first, last_old = last_old, last_new = last_new }, Edit)
  end
  function Edit:merge(b)
    local delta = self.last_new - self.last_old
    return Edit.new(
      math.min(self.first, b.first),
      math.max(self.last_old, b.last_old - delta),
      b.last_new + math.max(0, self.last_new - b.last_old)
    )
  end
  package.loaded["md_callouts.domain.edit"] = Edit
  local watch = require("md_callouts.infrastructure.watch")
  _G.edits, _G.reloads = {}, 0
  local function attach(generation)
    watch.attach(0, function(_, edit) _G.edits[#_G.edits + 1] = { edit.first, edit.last_old, edit.last_new } end,
      function() _G.reloads = _G.reloads + 1 end, generation)
  end
  vim.g.md_callouts_generation = 1
]]

T["подписка: правки такта сливаются в одну и приходят после такта"] = function()
  lines({ "a", "b", "c" })
  child.lua(WATCH .. [[
    attach(1)
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { "x" })
    vim.api.nvim_buf_set_lines(0, 2, 3, false, { "y", "z" })
    _G.sync = #_G.edits
  ]])
  eq(child.lua_get("_G.sync"), 0)
  child.lua("vim.wait(50)")
  eq(child.lua_get("_G.edits"), { { 0, 3, 4 } })
end

T["подписка: повторный attach заменяет прежнюю, новое поколение отцепляет"] = function()
  lines({ "a" })
  child.lua(WATCH .. [[
    attach(1)
    attach(1)
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { "x" })
    vim.wait(50)
    _G.twice = #_G.edits
    vim.g.md_callouts_generation = 2
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { "y" })
    vim.wait(50)
  ]])
  eq(child.lua_get("{ _G.twice, #_G.edits }"), { 1, 1 })
end

T["подписка: :e! зовёт перекраску с нуля и заводит подписку заново; undo после него доходит"] = function()
  local path = child.fn.tempname() .. ".md"
  vim.fn.writefile({ "a", "b" }, path)
  child.cmd("edit " .. path)
  child.lua(WATCH .. [[
    attach(1)
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { "x" })
    vim.wait(50)
    vim.cmd("edit!")
    vim.wait(50)
    _G.after_reload = { reloads = _G.reloads, edits = #_G.edits }
    vim.api.nvim_buf_set_lines(0, 1, 2, false, { "q" })
    vim.wait(50)
    vim.cmd("undo")
    vim.wait(50)
  ]])
  eq(child.lua_get("_G.after_reload"), { reloads = 1, edits = 1 })
  eq(child.lua_get("#_G.edits"), 3)
end

T["подписка: detach_all — отложенный проход не доходит"] = function()
  lines({ "a" })
  child.lua(WATCH .. [[
    attach(1)
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { "x" })
    watch.detach_all()
    vim.wait(50)
  ]])
  eq(child.lua_get("#_G.edits"), 0)
end

T["подписка: выгруженный буфер заново не подписывается"] = function()
  local path = child.fn.tempname() .. ".md"
  vim.fn.writefile({ "a" }, path)
  child.cmd("edit " .. path)
  child.lua(WATCH .. [[
    local buf = vim.api.nvim_get_current_buf()
    watch.attach(buf, function() end, function() _G.reloads = _G.reloads + 1 end, 1)
    vim.cmd("enew")
    vim.cmd("bunload " .. buf)
    vim.wait(50)
    _G.reloads_after = { _G.reloads, vim.api.nvim_buf_is_loaded(buf), buf, vim.api.nvim_get_current_buf() }
  ]])
  eq(child.lua_get("_G.reloads_after"), { 0, false, 1, 2 })
end

T["выгрузка буфера: setup ставит BufUnload в своей группе и метки с снимком снимаются"] = function()
  local path = child.fn.tempname() .. ".md"
  vim.fn.writefile({ "- ! a" }, path)
  child.lua([[ require("md_callouts").setup({}) ]])
  child.cmd("edit " .. path)
  child.lua("vim.wait(50)")
  local res = child.lua([[
    local buf = vim.api.nvim_get_current_buf()
    local ns = vim.api.nvim_get_namespaces().md_callouts
    local before = #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {})
    local hooks = #vim.api.nvim_get_autocmds({ group = "md_callouts", event = "BufUnload" })
    vim.cmd("enew")
    vim.cmd("bunload " .. buf)
    vim.cmd("buffer " .. buf)
    vim.wait(50)
    return { before > 0, hooks, #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}) == before }
  ]])
  eq(res, { true, 1, true })
end

return T
