-- Э5 и критерий 4. Соседи: раскраска трогает только свой namespace. Чужие метки на тех же строках,
-- conceallevel, concealcursor и чужие группы подсветки после нашей раскраски, перерисовки, правки,
-- выключения и включения — прежние. Настоящие render-markdown.nvim и markview.nvim (закреплены
-- в bin/deps) — в обоих порядках загрузки.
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
    error("чужие метки не успокоились за 3 с")
  end
  _G.nb = { others = others, ours = ours, settle = settle }
]]

local function load_neighbour(name)
  child.lua(
    [[
    local root, name = vim.fn.getcwd(), ...
    vim.opt.rtp:prepend(root .. "/.deps/" .. name .. ".nvim")
    vim.cmd("runtime! plugin/" .. name .. ".lua")
    require(name).setup({})
  ]],
    { name }
  )
end

local function our_setup()
  child.setup({ kinds = { ["!"] = { name = "Bang", icon = "✓" } } })
end

local function scenario(prefix)
  child.lua(HELPERS)
  child.lua("nb.settle(...)", { prefix })
  local before = child.lua("return nb.others(...)", { prefix })
  eq(child.lua("return nb.ours()") > 0, true)
  local screen = child.lua([[
    local p = vim.fn.screenpos(0, 3, 3)
    local s = {}
    for c = 1, vim.o.columns do s[c] = vim.fn.screenstring(p.row, c) end
    return table.concat(s)
  ]])
  eq(
    { icon_seen = screen:find("✓", 1, true) ~= nil, screen = screen },
    { icon_seen = true, screen = screen }
  )

  child.lua([[require("md_callouts").disable()]])
  child.lua("nb.settle(...)", { prefix })
  eq(child.lua("return nb.ours()"), 0)
  eq(child.lua("return nb.others(...)", { prefix }), before)

  child.lua([[require("md_callouts").enable()]])
  child.lua("nb.settle(...)", { prefix })
  eq(child.lua("return nb.ours()") > 0, true)
  eq(child.lua("return nb.others(...)", { prefix }), before)
end

local NEIGHBOURS = {
  { "render-markdown", "RenderMarkdown" },
  { "markview", "Markview" },
}

for _, nb in ipairs(NEIGHBOURS) do
  T[nb[1] .. ": сначала сосед, потом наш"] = function()
    child.boot(24, 80)
    load_neighbour(nb[1])
    our_setup()
    child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
    child.bo.filetype = "markdown"
    scenario(nb[2])
  end
  T[nb[1] .. ": сначала наш, потом сосед"] = function()
    child.boot(24, 80)
    our_setup()
    load_neighbour(nb[1])
    child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
    child.bo.filetype = "markdown"
    scenario(nb[2])
  end
  T[nb[1] .. ": буфер открыт до обоих, наш грузится последним"] = function()
    child.boot(24, 80)
    child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
    child.bo.filetype = "markdown"
    load_neighbour(nb[1])
    our_setup()
    scenario(nb[2])
  end
end

T["чужие метки на строках выносок, опции окна и чужие группы целы после раскраски и правок"] = function()
  child.boot(24, 80)
  child.api.nvim_buf_set_lines(0, 0, -1, false, LINES)
  child.bo.filetype = "markdown"
  child.lua([[
    vim.wo.conceallevel, vim.wo.concealcursor = 2, "n"
    vim.api.nvim_set_hl(0, "OtherGroup", { fg = 0xabcdef, bold = true })
    local ns = vim.api.nvim_create_namespace("other_plugin")
    for _, row in ipairs({ 2, 4, 5 }) do
      vim.api.nvim_buf_set_extmark(0, ns, row, 0, { end_row = row + 1, hl_group = "OtherGroup", hl_eol = true })
      vim.api.nvim_buf_set_extmark(0, ns, row, 0, { virt_text = { { "*", "OtherGroup" } }, virt_text_pos = "overlay" })
      vim.api.nvim_buf_set_extmark(0, ns, row, 2, { virt_text = { { "[x]", "OtherGroup" } }, virt_text_pos = "inline" })
      vim.api.nvim_buf_set_extmark(0, ns, row, 0, { sign_text = "O", conceal = "" , end_col = 1 })
    end
  ]])
  child.lua(HELPERS)
  local before = child.lua("return nb.others('Other')")
  our_setup()
  child.lua("nb.settle('Other')")
  eq(child.lua("return nb.ours()") > 0, true)
  eq(child.lua("return nb.others('Other')"), before)
  -- правка строки выноски: наша раскраска обновляется, чужие метки не тронуты нами
  child.api.nvim_buf_set_lines(0, 3, 4, false, { "- % теперь выноска" })
  child.lua("nb.settle('Other')")
  local after_edit = child.lua("return nb.others('Other')")
  child.lua([[require("md_callouts").disable()]])
  child.lua("nb.settle('Other')")
  eq(child.lua("return nb.others('Other')"), after_edit)
  eq(child.lua("return nb.ours()"), 0)
  child.lua([[require("md_callouts").enable()]])
  child.lua("nb.settle('Other')")
  eq(child.lua("return nb.others('Other')"), after_edit)
  eq(child.lua("return { vim.wo.conceallevel, vim.wo.concealcursor }"), { 2, "n" })
end

return T
