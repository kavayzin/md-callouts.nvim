-- Э5 и критерий 4. Соседи: раскраска трогает только свой namespace. Каждый сценарий идёт дважды —
-- контрольный прогон без нашего плагина и прогон с ним — и на каждом шаге (открытие, правки, disable,
-- enable) чужое обязано совпасть с контролем: метки всех других namespace, и безымянных
-- (nvim_buf_get_extmarks с ns = -1), все опции окна и буфера, вся подсветка, кроме наших групп,
-- matchadd окна и syntax буфера (находка Н10). Контроль доказывает, что сосед действительно рисует.
-- Настоящие render-markdown.nvim, markview.nvim и obsidian.nvim (закреплены в bin/deps) — во всех
-- порядках загрузки; буфер — файл во временном каталоге (он же хранилище obsidian).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local exam = require("exam.child")
local child = exam.new()

local T = MiniTest.new_set({ hooks = exam.hooks(child) })

local LINES = {
  "# Заголовок",
  "",
  "- ! купить молоко",
  "- обычный пункт",
  "  - ? вложенная выноска",
  "> - & в цитате",
  "- второй обычный",
  "",
  "```lua",
  "- ! не выноска",
  "```",
  "[ссылка](https://example.org) и `код`",
}

-- В дочернем Neovim: снимок чужого и ожидание, пока он перестанет меняться.
local HELPERS = [[
  local function others()
    local ours = vim.api.nvim_get_namespaces().md_callouts
    local names = {}
    for name, id in pairs(vim.api.nvim_get_namespaces()) do names[id] = name end
    local marks = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
      local d = m[4]
      if d.ns_id ~= ours then
        local ns = names[d.ns_id] or "безымянный"
        d.ns_id = nil
        marks[#marks + 1] = ns .. " " .. m[2] .. ":" .. m[3] .. " " .. vim.inspect(d, { newline = "", indent = "" })
      end
    end
    table.sort(marks)
    local hl = {}
    for name, def in pairs(vim.api.nvim_get_hl(0, {})) do
      if not name:find("^MdCallout") then
        hl[#hl + 1] = name .. " " .. vim.inspect(def, { newline = "", indent = "" })
      end
    end
    table.sort(hl)
    local opts = {}
    for name, info in pairs(vim.api.nvim_get_all_options_info()) do
      if info.scope == "win" then
        opts[#opts + 1] = "w:" .. name .. "=" .. vim.inspect(vim.wo[name])
      elseif info.scope == "buf" then
        opts[#opts + 1] = "b:" .. name .. "=" .. vim.inspect(vim.bo[name])
      end
    end
    table.sort(opts)
    return {
      marks = marks,
      hl = vim.fn.sha256(table.concat(hl, "\n")),
      opts = opts,
      matches = vim.fn.getmatches(),
      syntax = vim.fn.sha256(vim.fn.execute("syntax list")),
    }
  end
  local function ours()
    local id = vim.api.nvim_get_namespaces().md_callouts
    return id and #vim.api.nvim_buf_get_extmarks(0, id, 0, -1, {}) or 0
  end
  local function settle()
    local last, stable = nil, 0
    for _ = 1, 100 do
      vim.cmd("redraw!")
      vim.wait(30)
      local s = vim.inspect({ others(), ours() })
      stable = (s == last) and stable + 1 or 0
      last = s
      if stable >= 3 then return end
    end
    error("чужие метки не успокоились за 3 с (задержка соседа, не наша)")
  end
  _G.nb = { others = others, ours = ours, settle = settle }
]]

-- Задержка перерисовки соседа — 0 (решение владельца 7811327349, п. 4): проверяем сосуществование,
-- а не их тайминг.
local NEIGHBOUR_OPTS = {
  ["render-markdown"] = function()
    return { debounce = 0 }
  end,
  markview = function()
    return { preview = { debounce = 0 } }
  end,
  obsidian = function(dir)
    return {
      workspaces = { { name = "exam", path = dir } },
      legacy_commands = false,
      ui = { enable = true, update_debounce = 0, ignore_conceal_warn = true },
    }
  end,
}

local function load_neighbour(name, dir)
  child.lua(
    [[
    local root, name, opts = vim.fn.getcwd(), ...
    vim.opt.rtp:prepend(root .. "/.deps/" .. name .. ".nvim")
    vim.cmd("runtime! plugin/" .. name .. ".lua")
    require(name).setup(opts)
  ]],
    { name, NEIGHBOUR_OPTS[name](dir) }
  )
end

-- Буфер — файл в каталоге хранилища (obsidian рисует только в нём); правки — через API.
local function open_buffer()
  child.lua(
    [[
    local lines = ...
    vim.fn.writefile(lines, _G.__nb_dir .. "/note.md")
    vim.cmd("edit " .. vim.fn.fnameescape(_G.__nb_dir .. "/note.md"))
  ]],
    { LINES }
  )
end

local function edit()
  -- обычный пункт становится выноской заменой строки; внутрь строки с чужими метками вставлен символ;
  -- выше вставлены две строки (сдвиг чужих меток)
  child.api.nvim_buf_set_lines(0, 3, 4, false, { "- % теперь выноска" })
  child.api.nvim_buf_set_text(0, 6, 2, 6, 2, { "! " })
  child.api.nvim_buf_set_lines(0, 2, 2, false, { "- ? новая выноска", "текст" })
end

-- Прогон: order — шаги загрузки; ответ — снимки чужого и число наших меток по шагам.
local function run(ours, order, prepare)
  child.boot(24, 80)
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  child.lua("_G.__nb_dir = ...", { dir })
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
      load_neighbour(step, dir)
    end
  end
  child.lua(HELPERS)
  local snaps, counts = {}, {}
  local function snap(name)
    child.lua("nb.settle()")
    snaps[#snaps + 1] = { step = name, others = child.lua("return nb.others()") }
    counts[#counts + 1] = child.lua("return nb.ours()")
  end
  snap("открытие")
  edit()
  snap("правки")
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

local function scenario(order, key, prepare)
  key = key
    .. ":"
    .. table.concat(
      vim.tbl_filter(function(step)
        return step ~= "ours"
      end, order),
      " "
    )
  controls[key] = controls[key] or run(false, order, prepare)
  local control = controls[key]
  for _, s in ipairs(control) do
    -- сосед рисует: иначе сравнение с контролем ничего не проверяет
    eq(
      { step = s.step, neighbour_marks = #s.others.marks > 0 },
      { step = s.step, neighbour_marks = true }
    )
  end
  local got, counts = run(true, order, prepare)
  for i, s in ipairs(control) do
    eq({ step = s.step, others = got[i].others }, { step = s.step, others = s.others })
  end
  eq({ counts[1] > 0, counts[2] > 0, counts[3], counts[4] > 0 }, { true, true, 0, true })
end

for _, nb in ipairs({ "render-markdown", "markview", "obsidian" }) do
  T[nb .. ": сначала сосед, потом наш"] = function()
    scenario({ nb, "ours", "buffer" }, nb)
  end
  T[nb .. ": сначала наш, потом сосед"] = function()
    scenario({ "ours", nb, "buffer" }, nb)
  end
  T[nb .. ": буфер открыт до обоих, наш грузится последним"] = function()
    scenario({ "buffer", nb, "ours" }, nb)
  end
end

T["чужие метки на каждой строке (и безымянный namespace), matchadd, syntax, опции и группы целы"] = function()
  scenario({ "buffer", "ours" }, "синтетический", function()
    child.lua([[
      vim.api.nvim_create_autocmd("FileType", { pattern = "markdown", callback = function(ev)
        vim.wo.conceallevel, vim.wo.concealcursor = 2, "n"
        vim.api.nvim_set_hl(0, "OtherGroup", { fg = 0xabcdef, bold = true })
        local named, anon = vim.api.nvim_create_namespace("other_plugin"), vim.api.nvim_create_namespace("")
        for row = 0, vim.api.nvim_buf_line_count(ev.buf) - 1 do
          local len = #vim.api.nvim_buf_get_lines(ev.buf, row, row + 1, false)[1]
          vim.api.nvim_buf_set_extmark(ev.buf, named, row, 0, { end_row = row + 1, hl_group = "OtherGroup", hl_eol = true })
          vim.api.nvim_buf_set_extmark(ev.buf, named, row, 0, { virt_text = { { "*", "OtherGroup" } }, virt_text_pos = "overlay" })
          vim.api.nvim_buf_set_extmark(ev.buf, anon, row, math.min(2, len), { virt_text = { { "[x]", "OtherGroup" } }, virt_text_pos = "inline" })
          vim.api.nvim_buf_set_extmark(ev.buf, anon, row, 0, { sign_text = "O", conceal = "", end_col = math.min(1, len) })
        end
        vim.fn.matchadd("OtherGroup", "молоко")
        vim.cmd("syntax keyword OtherKeyword пункт")
      end })
    ]])
  end)
end

return T
