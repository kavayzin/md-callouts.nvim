---Порт постоянных меток в своём namespace (К2–К4). Только свой namespace: чужие метки порт не видит и не
---трогает. `replace` чистит свои метки строк `first`..`last` (не включая) и ставит метки раскраски; метки
---других строк не задевает. `anchors` читает якоря символа из меток, а не из памяти: рисование идёт от них.
---@class md_callouts.MarkPort
---@field replace fun(buf:integer, first:integer, last:integer, paintings:table<integer, md_callouts.Painting>)
---@field clear fun(buf:integer)
---@field anchors fun(buf:integer, row:integer):{col:integer, end_col:integer}[]
---@hsl contract
local MarkPort = {}

return MarkPort
