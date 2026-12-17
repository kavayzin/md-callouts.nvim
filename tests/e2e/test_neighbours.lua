-- Э5 и критерий 4. Соседи: раскраска трогает только свой namespace. Каждый сценарий идёт дважды —
-- контрольный прогон без нашего плагина и прогон с ним — и на каждом шаге (открытие, правки, disable,
-- enable) чужое обязано совпасть с контролем: метки всех других namespace, и безымянных
-- (nvim_buf_get_extmarks с ns = -1), все опции окна и буфера, вся подсветка, кроме наших групп,
-- matchadd окна и syntax буфера (находка Н10). Контроль доказывает, что сосед действительно рисует.
-- Настоящие render-markdown.nvim, markview.nvim и obsidian.nvim (закреплены в bin/deps) — во всех
-- порядках загрузки; буфер — файл во временном каталоге (он же хранилище obsidian).
-- Каждый шаг загрузки (буфер, сосед, наш) кончается, когда мир успокоился: разбор tree-sitter
-- доведён до конца со вставками, кадр нарисован, чужое перестало меняться. Иначе сосед снимает
-- мир на полпути: markview берёт fg группы MarkviewInlineCode из @markup.raw, а её Neovim заводит
-- только первым кадром, который рисует вставку markdown_inline после асинхронного разбора — успел
-- кадр до setup соседа или нет, решала гонка (Э-9, вердикт 7816291308).
-- Быстрый срез (bin/check): у каждого соседа один порядок, порядки по кругу (каждый порядок и
-- каждый сосед есть); полный (bin/exam): все порядки у всех.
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
    -- группы — списком строк «имя определение»: расхождение называет группу (Э-9)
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
      hl = hl,
      opts = opts,
      matches = vim.fn.getmatches(),
      syntax = vim.fn.sha256(vim.fn.execute("syntax list")),
    }
  end
  local function ours()
    local id = vim.api.nvim_get_namespaces().md_callouts
    return id and #vim.api.nvim_buf_get_extmarks(0, id, 0, -1, {}) or 0
  end
  -- разбор tree-sitter всех загруженных буферов — до конца, со вставками (без этого кадр рисует
  -- буфер без вставок, и группы их захватов заводятся позже — Э-9)
  local function parse_all()
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(b) then
        local parser = vim.treesitter.get_parser(b, nil, { error = false })
        if parser then
          parser:parse(true)
        end
      end
    end
  end
  local function settle()
    parse_all()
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
  _G.nb = { others = others, ours = ours, settle = settle, parse_all = parse_all }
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
  -- выше вставлены две строки (сдвиг чужих меток). Правка и разбор tree-sitter до конца — одним
  -- запросом: кадр между ними рисовал бы строку по старому дереву, а метка conceal_lines подсветчика
  -- tree-sitter постоянная и остаётся на чужой строке (Э-9, опыт: obsidian, 2 из 20 под нагрузкой —
  -- то в контроле, то с нами)
  child.lua(
    [[vim.api.nvim_buf_set_lines(0, 3, 4, false, { "- % теперь выноска" }); nb.parse_all()]]
  )
  child.lua([[vim.api.nvim_buf_set_text(0, 6, 2, 6, 2, { "! " }); nb.parse_all()]])
  child.lua(
    [[vim.api.nvim_buf_set_lines(0, 2, 2, false, { "- ? новая выноска", "текст" }); nb.parse_all()]]
  )
end

-- Прогон: order — шаги загрузки; ответ — снимки чужого и число наших меток по шагам.
local function run(ours, order, prepare)
  child.boot(24, 80)
  child.lua(HELPERS)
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
    -- шаг кончен, когда мир успокоился: следующий шаг видит один и тот же мир в контроле и с нами
    child.lua("nb.settle()")
  end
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
    local want, have = {}, {}
    for _, line in ipairs(s.others.hl) do
      want[line] = true
    end
    for _, line in ipairs(got[i].others.hl) do
      have[line] = true
    end
    local diff = {}
    for line in pairs(want) do
      diff[#diff + 1] = not have[line] and ("только в контроле: " .. line) or nil
    end
    for line in pairs(have) do
      diff[#diff + 1] = not want[line] and ("только с нами: " .. line) or nil
    end
    table.sort(diff)
    eq({ step = s.step, hl = diff }, { step = s.step, hl = {} })
    eq(
      { step = s.step, others = vim.tbl_extend("force", got[i].others, { hl = #got[i].others.hl }) },
      { step = s.step, others = vim.tbl_extend("force", s.others, { hl = #s.others.hl }) }
    )
  end
  eq({ counts[1] > 0, counts[2] > 0, counts[3], counts[4] > 0 }, { true, true, 0, true })
end

local ORDERS = {
  {
    "сначала сосед, потом наш",
    function(nb)
      return { nb, "ours", "buffer" }
    end,
  },
  {
    "сначала наш, потом сосед",
    function(nb)
      return { "ours", nb, "buffer" }
    end,
  },
  {
    "буфер открыт до обоих, наш грузится последним",
    function(nb)
      return { "buffer", nb, "ours" }
    end,
  },
}
-- Быстрый срез: номер порядка ORDERS у соседа.
local FAST_ORDER = { ["render-markdown"] = 1, obsidian = 2, markview = 3 }

for _, nb in ipairs({ "render-markdown", "markview", "obsidian" }) do
  for i, o in ipairs(ORDERS) do
    if exam.full or FAST_ORDER[nb] == i then
      T[nb .. ": " .. o[1]] = function()
        scenario(o[2](nb), nb)
      end
    end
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
