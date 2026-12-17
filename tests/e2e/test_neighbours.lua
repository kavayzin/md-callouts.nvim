-- Э5 и критерий 4. Соседи: раскраска трогает только свой namespace. Каждый сценарий идёт дважды —
-- контрольный прогон без нашего плагина и прогон с ним — и на каждом шаге (открытие, правка, disable,
-- enable) чужое (метки всех других namespace, conceallevel, concealcursor, группы соседа) обязано
-- совпасть с контролем. Контроль доказывает, что сосед действительно рисует. Настоящие
-- render-markdown.nvim и markview.nvim (закреплены в bin/deps) — во всех порядках загрузки.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local child = require("exam.child").new()

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

local LINES = {
  "# Заголовок",
  "",
  "- ! купить молоко",
  "- обычный пункт",
  "  - ? вложенная выноска",
  "> - & в цитате",
  "",
  "```lua",
  "- ! не выноска",
  "```",
  "[ссылка](https://example.org) и `код`",
}

-- В дочернем Neovim: снимок чужого (метки всех namespace, кроме нашего, без id; опции окна;
-- группы подсветки соседа) и ожидание, пока он перестанет меняться.
local HELPERS = [[
  local function others(groups_prefix)
    local ours = vim.api.nvim_get_namespaces().md_callouts
    local marks = {}
    for name, id in pairs(vim.api.nvim_get_namespaces()) do
      if id ~= ours then
        for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, id, 0, -1, { details = true })) do
          local d = m[4]
          d.ns_id = nil
          marks[#marks + 1] = name .. " " .. m[2] .. ":" .. m[3] .. " " .. vim.inspect(d, { newline = "", indent = "" })
        end
      end
    end
    table.sort(marks)
    local hl = {}
    for name, def in pairs(vim.api.nvim_get_hl(0, {})) do
      if groups_prefix and name:find("^" .. groups_prefix) then
        hl[#hl + 1] = name .. " " .. vim.inspect(def, { newline = "", indent = "" })
      end
    end
    table.sort(hl)
    return {
      marks = marks,
      hl = hl,
      conceallevel = vim.wo.conceallevel,
      concealcursor = vim.wo.concealcursor,
    }
  end
  local function ours()
    local id = vim.api.nvim_get_namespaces().md_callouts
    return id and #vim.api.nvim_buf_get_extmarks(0, id, 0, -1, {}) or 0
  end
  local function settle(prefix)
    local last, stable = nil, 0
    for _ = 1, 100 do
      vim.cmd("redraw!")
      vim.wait(30)
      local s = vim.inspect({ others(prefix), ours() })
      stable = (s == last) and stable + 1 or 0
      last = s
      if stable >= 3 then return end
    end
    error("чужие метки не успокоились за 3 с (задержка соседа, не наша)")
  end
  _G.nb = { others = others, ours = ours, settle = settle }
]]

-- Задержка перерисовки соседа (render-markdown — 100 мс, markview — 150 мс по умолчанию) — 0: иначе
-- снимок «чужое успокоилось» снимается до их отложенной перерисовки (опыт research #2: контроль
-- и прогон с нами расходятся на метке соседа в правленой строке).
local NEIGHBOUR_OPTS = {
  ["render-markdown"] = { debounce = 0 },
  markview = { preview = { debounce = 0 } },
}

local function load_neighbour(name)
  child.lua(
    [[
    local root, name, opts = vim.fn.getcwd(), ...
    vim.opt.rtp:prepend(root .. "/.deps/" .. name .. ".nvim")
    vim.cmd("runtime! plugin/" .. name .. ".lua")
    require(name).setup(opts)
  ]],
    { name, NEIGHBOUR_OPTS[name] }
  )
end

-- Шаги сценария. ours = false — контроль: наш плагин не грузится, его шаги пропускаются.
local function open_buffer()
  child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
  child.bo.filetype = "markdown"
end

local function edit()
  -- обычный пункт становится выноской, выше вставлены две строки (сдвиг чужих меток)
  child.api.nvim_buf_set_lines(0, 3, 4, false, { "- % теперь выноска" })
  child.api.nvim_buf_set_lines(0, 2, 2, false, { "- ? новая выноска", "текст" })
end

-- Прогон: order — список шагов загрузки; ответ — снимки чужого и число наших меток по шагам.
local function run(ours, order, prefix, prepare)
  child.boot(24, 80)
  if prepare then
    prepare()
  end
  for _, step in ipairs(order) do
    if step == "ours" then
      if ours then
        child.setup({ kinds = { ["!"] = { name = "Bang", icon = "✓" } } })
      end
    elseif step == "buffer" then
      open_buffer()
    else
      load_neighbour(step)
    end
  end
  child.lua(HELPERS)
  local snaps, counts = {}, {}
  local function snap(name)
    child.lua("nb.settle(...)", { prefix })
    snaps[#snaps + 1] = { step = name, others = child.lua("return nb.others(...)", { prefix }) }
    counts[#counts + 1] = child.lua("return nb.ours()")
  end
  snap("открытие")
  edit()
  snap("правка")
  if ours then
    child.lua([[require("md_callouts").disable()]])
  end
  snap("disable")
  if ours then
    child.lua([[require("md_callouts").enable()]])
  end
  snap("enable")
  return snaps, counts
end

-- Контроль зависит только от порядка шагов без нашего плагина: одинаковые не гоняются дважды.
local controls = {}

local function scenario(order, prefix, prepare)
  local key = table.concat(
    vim.tbl_filter(function(step)
      return step ~= "ours"
    end, order),
    " "
  ) .. " " .. prefix
  controls[key] = controls[key] or run(false, order, prefix, prepare)
  local control = controls[key]
  for _, s in ipairs(control) do
    -- сосед рисует: иначе сравнение с контролем ничего не проверяет
    eq(
      { step = s.step, neighbour_marks = #s.others.marks > 0 },
      { step = s.step, neighbour_marks = true }
    )
  end
  local got, counts = run(true, order, prefix, prepare)
  eq(got, control)
  eq({ counts[1] > 0, counts[2] > 0, counts[3], counts[4] > 0 }, { true, true, 0, true })
end

local NEIGHBOURS = {
  { "render-markdown", "RenderMarkdown" },
  { "markview", "Markview" },
}

for _, nb in ipairs(NEIGHBOURS) do
  T[nb[1] .. ": сначала сосед, потом наш"] = function()
    scenario({ nb[1], "ours", "buffer" }, nb[2])
  end
  T[nb[1] .. ": сначала наш, потом сосед"] = function()
    scenario({ "ours", nb[1], "buffer" }, nb[2])
  end
  T[nb[1] .. ": буфер открыт до обоих, наш грузится последним"] = function()
    scenario({ "buffer", nb[1], "ours" }, nb[2])
  end
end

T["чужие метки на строках выносок, опции окна и чужие группы целы после раскраски и правок"] = function()
  scenario({ "buffer", "ours" }, "Other", function()
    child.lua([[
      vim.api.nvim_create_autocmd("FileType", { pattern = "markdown", callback = function(ev)
        vim.wo.conceallevel, vim.wo.concealcursor = 2, "n"
        vim.api.nvim_set_hl(0, "OtherGroup", { fg = 0xabcdef, bold = true })
        local ns = vim.api.nvim_create_namespace("other_plugin")
        for _, row in ipairs({ 2, 4, 5 }) do
          vim.api.nvim_buf_set_extmark(ev.buf, ns, row, 0, { end_row = row + 1, hl_group = "OtherGroup", hl_eol = true })
          vim.api.nvim_buf_set_extmark(ev.buf, ns, row, 0, { virt_text = { { "*", "OtherGroup" } }, virt_text_pos = "overlay" })
          vim.api.nvim_buf_set_extmark(ev.buf, ns, row, 2, { virt_text = { { "[x]", "OtherGroup" } }, virt_text_pos = "inline" })
          vim.api.nvim_buf_set_extmark(ev.buf, ns, row, 0, { sign_text = "O", conceal = "", end_col = 1 })
        end
      end })
    ]])
  end)
  eq(child.lua("return { vim.wo.conceallevel, vim.wo.concealcursor }"), { 2, "n" })
end

return T
