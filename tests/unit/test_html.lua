-- HTML-блок CommonMark: условия начала 1–7 и конца 1–5; одно место — `html.start` и `html.ends`.
local MiniTest = require("mini.test")
local eq = MiniTest.expect.equality
local html = require("md_callouts.domain.html")

local T = MiniTest.new_set()

local STARTS = {
  { "<script>", 1 },
  { "<SCRIPT src=x>", 1 },
  { "<pre>", 1 },
  { "<style", 1 },
  { "<textarea\t>", 1 },
  { "<!-- x", 2 },
  { "<?php", 3 },
  { "<!DOCTYPE html>", 4 },
  { "<![CDATA[x", 5 },
  { "<div>", 6 },
  { "</div>", 6 },
  { "<DIV class=a>", 6 },
  { "<hr/>", 6 },
  { "<h1", 6 },
  { "<table x", 6 },
  { '<a href="x">', 7 },
  { "</a>", 7 },
  { "<x-y>", 7 },
  { "<a b c='d' e=\"f\" g=h />", 7 },
  { "<a>  ", 7 },
}
local NOT_STARTS = {
  "text",
  "<",
  "<scripty>x",
  "<prefix>x",
  "<![cdata[x",
  "<!1",
  "<divx>y",
  "<h7>y",
  "<a b=>",
  "<a b='c>",
  "<a 1=2>",
  "<a>x",
  '<a href="x"c="y">',
  "</a b>",
  "< a>",
}

T["начало блока: условия 1–7"] = function()
  for _, c in ipairs(STARTS) do
    eq({ c[1], html.start(c[1], 0, false) }, { c[1], c[2] })
  end
  for _, line in ipairs(NOT_STARTS) do
    eq({ line, html.start(line, 0, false) }, { line, nil })
  end
end

T["начало блока читает строку с байта после отступа"] = function()
  eq(html.start("  <div>", 2, false), 6)
  eq(html.start("> <!-- x", 2, false), 2)
end

T["вид 7 не перебивает абзац, виды 1–6 перебивают"] = function()
  for _, c in ipairs(STARTS) do
    local want = c[2] < 7 and c[2] or nil
    eq({ c[1], html.start(c[1], 0, true) }, { c[1], want })
  end
end

T["конец блока 1–5: условие находится в строке с байта col; 6 и 7 строкой не кончаются"] = function()
  eq(html.ends(1, "x </script>", 0), true)
  eq(html.ends(1, "</PRE>", 0), true)
  eq(html.ends(1, "</style> y", 0), true)
  eq(html.ends(1, "</textarea>", 0), true)
  eq(html.ends(1, "</div>", 0), false)
  eq(html.ends(2, "a --> b", 0), true)
  eq(html.ends(2, "a -> b", 0), false)
  eq(html.ends(3, "x ?> y", 0), true)
  eq(html.ends(3, "x > y", 0), false)
  eq(html.ends(4, "<!DOCTYPE html>", 0), true)
  eq(html.ends(4, "<!DOCTYPE html", 0), false)
  eq(html.ends(5, "x]]>", 0), true)
  eq(html.ends(5, "x]>", 0), false)
  eq(html.ends(6, "-->", 0), false)
  eq(html.ends(7, "-->", 0), false)
  eq(html.ends(2, "a --> x", 2), true)
  eq(html.ends(2, "a --> x", 4), false)
end

T["закон: блок, начатый и закрытый одной строкой, тем же условием кончается при продолжении"] = function()
  local starts =
    { "<!-- x -->", "<?x?>", "<![CDATA[x]]>", "<!A>", "<script></script>", "<pre>x</pre>" }
  for _, line in ipairs(starts) do
    local kind = html.start(line, 0, false)
    eq({ line, kind ~= nil and html.ends(kind, line, 0) }, { line, true })
  end
  -- строка открытия без конца условие не закрывает, строка продолжения с концом закрывает
  local opening = { { "<!-- x", "y -->" }, { "<?x", "?>" }, { "<![CDATA[", "]]>" }, { "<!A", ">" } }
  for _, pair in ipairs(opening) do
    local kind = html.start(pair[1], 0, false)
    eq({ pair[1], html.ends(kind, pair[1], 0) }, { pair[1], false })
    eq({ pair[2], html.ends(kind, pair[2], 0) }, { pair[2], true })
  end
end

return T
