---Порт постоянных меток в своём namespace (К2–К4). Только свой namespace: чужие метки порт не видит и не
---трогает. `replace` чистит свои метки строк `first`..`last` (не включая) и ставит метки раскраски; метки
---других строк не задевает; при `last >= число строк буфера` чистит и метки ниже последней строки (куда Neovim
---относит метки стёртого хвоста — П-6). `clear` снимает все свои метки буфера: `full` — это `clear`, затем
---постановка (после `:e!` в укоротившемся файле метки ниже конца не остаются). `anchors` читает якоря символа из меток, а не из памяти: рисование идёт от них; `marker` — байт маркера, где
---начинается метка цвета строки (правка до пересчёта разорвала строку между ними — сам якорь); `spaced` — после иконки вторая клетка (#5).
---@class md_callouts.MarkPort
---@field replace fun(buf:integer, first:integer, last:integer, paintings:table<integer, md_callouts.Painting>)
---@field space fun(buf:integer, row:integer, col:integer, on:boolean)  показать или снять вторую клетку у якоря (#5), если она есть
---@field clear fun(buf:integer)
---@field anchors fun(buf:integer, row:integer):{col:integer, end_col:integer, marker:integer, spaced:true|nil}[]
---@hsl contract
local MarkPort = {}

return MarkPort
