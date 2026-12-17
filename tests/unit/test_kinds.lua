-- Символ, вид, набор видов, настройка: что строится, а что отказ значением с путём поля (CLAUDE.md).
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local Symbol = require("md_callouts.domain.symbol")
local Kind = require("md_callouts.domain.kind")
local Kinds = require("md_callouts.domain.kinds")
local Options = require("md_callouts.domain.options")
local Refusal = require("md_callouts.domain.refusal")

local T = MiniTest.new_set()

local function units(sym)
  return vim.tbl_map(function(u)
    return { u.col, u.end_col }
  end, sym.units)
end

T["отказ хранит путь, значение и правило как даны"] = function()
  local r = Refusal.new({ "kinds", 1, "icon" }, "abc", "иконка — один знак")
  eq(
    { r.path, r.value, r.reason },
    { { "kinds", 1, "icon" }, "abc", "иконка — один знак" }
  )
end

T["символ — слово до пробела, таба или конца строки целиком"] = function()
  local s = Symbol.read("- !! x", 2)
  eq({ s.text, s.col, s.end_col }, { "!!", 2, 4 })
  s = Symbol.read("-\t-> x", 2)
  eq({ s.text, s.col, s.end_col }, { "->", 2, 4 })
  s = Symbol.read("- !", 2)
  eq({ s.text, s.col, s.end_col }, { "!", 2, 3 })
end

T["обратная косая перед пунктуацией ASCII — запись этого знака, перед прочим — знак слова"] = function()
  local s = Symbol.read("- \\+ x", 2)
  eq({ s.text, s.col, s.end_col, units(s) }, { "+", 2, 4, { { 2, 4 } } })
  s = Symbol.read("- \\\\+ x", 2)
  eq({ s.text, units(s) }, { "\\+", { { 2, 4 }, { 4, 5 } } })
  s = Symbol.read("- \\a x", 2)
  eq({ s.text, units(s) }, { "\\a", { { 2, 3 }, { 3, 4 } } })
  s = Symbol.read("- ! \\", 4)
  eq(s.text, "\\")
  s = Symbol.read("- &#33; x", 2)
  eq(s.text, "&#33;")
end

T["запись символа делится по знакам UTF-8"] = function()
  local s = Symbol.read("- é🔥 x", 2)
  eq({ s.text, s.end_col, units(s) }, { "é🔥", 8, { { 2, 4 }, { 4, 8 } } })
end

T["слова нет — символа нет"] = function()
  eq(Symbol.read("- ", 2), nil)
  eq(Symbol.read("-  x", 2), nil)
  eq(Symbol.read("", 0), nil)
end

T["слово символа: непустая строка без пробела, таба, CR и LF"] = function()
  for _, ok in ipairs({ "!", "!!", "->", "\\", "a", "1.", "é" }) do
    eq({ ok, (Symbol.check(ok)) }, { ok, true })
  end
  for _, bad in ipairs({ "", " ", "\t", "\n", "\r", "a b", "!\t", " !", 1, true }) do
    local ok, reason = Symbol.check(bad)
    eq({ ok, type(reason) }, { false, "string" })
  end
end

T["вид строится только верным: имя — буквы и цифры, иконка — один знак, тема — имя группы"] = function()
  local k = Kind.new("!", "Hot", "🔥", "DiagnosticError")
  eq(
    { k.symbol, k.name, k.group, k.icon, k.theme },
    { "!", "Hot", "MdCalloutHot", "🔥", "DiagnosticError" }
  )
  local cases = {
    { { " ", "A", "x", "Comment" }, "symbol", " " },
    { { "!", "", "x", "Comment" }, "name", "" },
    { { "!", "a b", "x", "Comment" }, "name", "a b" },
    { { "!", 1, "x", "Comment" }, "name", 1 },
    { { "!", "A", "", "Comment" }, "icon", "" },
    { { "!", "A", "abc", "Comment" }, "icon", "abc" },
    { { "!", "A", 1, "Comment" }, "icon", 1 },
    { { "!", "A", "x", "" }, "theme", "" },
    { { "!", "A", "x", "a b" }, "theme", "a b" },
    { { "!", "A", "x", nil }, "theme", nil },
  }
  for _, c in ipairs(cases) do
    local kind, refusal = Kind.new(unpack(c[1], 1, 4))
    eq({ kind, refusal.path, refusal.value }, { nil, { c[2] }, c[3] })
  end
end

T["без настройки — семь видов по умолчанию, группы темы названы"] = function()
  local kinds = Kinds.build(nil)
  eq(kinds:symbols(), { "!", "$", "%", "&", "?", "@", "~" })
  local want = {
    ["&"] = { "Note", "✎", "DiagnosticInfo" },
    ["?"] = { "Question", "¿", "DiagnosticWarn" },
    ["!"] = { "Important", "‼", "DiagnosticError" },
    ["~"] = { "Misc", "◆", "Comment" },
    ["@"] = { "Person", "☺", "Identifier" },
    ["$"] = { "Money", "¤", "String" },
    ["%"] = { "Percent", "‰", "DiagnosticHint" },
  }
  for symbol, w in pairs(want) do
    local k = kinds:get(symbol)
    eq({ symbol, k.name, k.icon, k.theme }, { symbol, w[1], w[2], w[3] })
  end
  eq(kinds:get("="), nil)
end

T["символы набора — по возрастанию, возвращается копия"] = function()
  local kinds = Kinds.build({ ["="] = { name = "Same", icon = "≡" } })
  local list = kinds:symbols()
  eq(list, { "!", "$", "%", "&", "=", "?", "@", "~" })
  list[1] = "X"
  eq(kinds:symbols()[1], "!")
end

T["настройка переопределяет вид по полям, false снимает вид, новый вид получает тему Special"] = function()
  local kinds = Kinds.build({
    ["!"] = { icon = "X" },
    ["?"] = false,
    ["="] = { name = "Same", icon = "≡" },
    ["%"] = { theme = "Title" },
  })
  local bang = kinds:get("!")
  eq({ bang.name, bang.icon, bang.theme }, { "Important", "X", "DiagnosticError" })
  eq(kinds:get("?"), nil)
  local same = kinds:get("=")
  eq({ same.group, same.theme }, { "MdCalloutSame", "Special" })
  eq(kinds:get("%").theme, "Title")
end

T["набор не меняет настройку и строится заново от умолчаний"] = function()
  local raw = { ["!"] = { icon = "X" } }
  Kinds.build(raw)
  eq(raw, { ["!"] = { icon = "X" } })
  eq(Kinds.build({}):get("!").icon, "‼")
end

T["отказ набора называет путь поля, ключ — как дан"] = function()
  local function refusal(raw)
    local kinds, r = Kinds.build(raw)
    eq(kinds, nil)
    return r.path
  end
  eq(refusal("x"), { "kinds" })
  eq(refusal({ [1] = { name = "A", icon = "x" } }), { "kinds", 1 })
  eq(refusal({ ["a b"] = { name = "A", icon = "x" } }), { "kinds", "a b" })
  eq(refusal({ ["="] = 5 }), { "kinds", "=" })
  eq(refusal({ ["="] = true }), { "kinds", "=" })
  eq(refusal({ ["="] = { icon = "x" } }), { "kinds", "=", "name" })
  eq(refusal({ ["="] = { name = "A" } }), { "kinds", "=", "icon" })
  eq(refusal({ ["="] = { name = "A", icon = "ab" } }), { "kinds", "=", "icon" })
  eq(refusal({ ["="] = { name = "A", icon = "x", theme = "a b" } }), { "kinds", "=", "theme" })
end

T["отказ при нескольких ошибках всегда один и тот же"] = function()
  local raw = { ["="] = { icon = "x" }, ["+"] = { name = "A" }, [2] = {} }
  local _, first = Kinds.build(raw)
  for _ = 1, 20 do
    local _, again = Kinds.build(raw)
    eq(again.path, first.path)
  end
end

T["настройка: умолчание, типы файлов, отказ значением"] = function()
  local o = Options.new(nil)
  eq(o.filetypes, { "markdown" })
  eq(o.kinds:get("!").name, "Important")
  o = Options.new({ filetypes = { "markdown", "text" } })
  eq(o.filetypes, { "markdown", "text" })
  local _, r = Options.new("x")
  eq({ r.path, r.value }, { {}, "x" })
  _, r = Options.new({ kinds = { ["="] = { name = "A" } } })
  eq(r.path, { "kinds", "=", "icon" })
  for _, bad in ipairs({ "markdown", { "" }, { 1 }, { "a", false }, { a = "b" } }) do
    local o2, r2 = Options.new({ filetypes = bad })
    eq({ o2, r2.path, r2.value }, { nil, { "filetypes" }, bad })
  end
end

return T
