# md-callouts.nvim

Плагин Neovim для markdown: пункт списка с символом после маркера — выноска. Пишешь `- ! купить молоко` —
пункт окрашен цветом вида `!`, на месте символа иконка. Аналог list-callouts в Obsidian.

![Пункты списка с символом становятся цветными, на месте символа — иконка](media/demo.gif)

В ролике цвета и иконки заданы настройкой `kinds`; без неё — виды из таблицы «Виды по умолчанию».

Дизайн и решения владельца — issue #1. Цель этапа — milestone «1 — Первая версия: пункт с символом».

```bash
bin/check        # инструменты, формат, линтер, тесты
```

## Установка
lazy.nvim (в LazyVim — файл `lua/plugins/md-callouts.lua`). Плагин грузится при первом markdown-буфере и сразу его красит;
без `setup()` он ничего не рисует, а строка ниже сама зовёт `setup()` через `opts`:

```lua
{
  "kavayzin/md-callouts.nvim",
  ft = "markdown",
  opts = {},
}
```

Справка в Neovim: `:help md-callouts`.

## Настройка
`opts` — таблица для `setup()`; ошибка настройки — исключение из `setup()` с понятным текстом.
- `kinds` — «символ → вид»: `{ name, icon, theme, color }` или `false` (снять вид). `color` — только `#rrggbb`
  (нужен `termguicolors`): с ним группа вида не связана с темой. Для символа из таблицы ниже недостающие
  поля остаются прежними; для нового символа `name` и `icon` обязательны, `theme` по умолчанию `Special`.
- `filetypes` — типы файлов для раскраски, по умолчанию `{ "markdown" }`.
- `icon_space` — `true`: между иконкой и текстом на клетку больше, две вместо одной (по умолчанию `false`); у выноски без текста
  клетки нет, а там, где иконка снята (`reveal`), текст не сдвигается.
- `reveal` — когда вместо иконки видна запись символа (цвет остаётся): `cursor_line` — на строке курсора окна
  (по умолчанию `true`); `modes` — режимы (первая буква `mode()`), в которых видны все строки текущего окна
  (по умолчанию `{ "i" }`).

Иконки стоят в одном столбце при символе любой длины: иконка — в первой клетке записи символа. Остаток записи
(`>` у `->`, `+` у `\+` с видимой косой) при `conceallevel` 2 и 3 скрыт, и до текста ровно одна клетка; при 0 и 1, а также
на строке курсора и в выделении, где `concealcursor` снимает скрытие, он закрыт пробелами — до текста клеток больше на
остаток. Саму `conceallevel` плагин не меняет.

Маркер и символ всегда в цвете вида; в тексте за ними код, жирный и ссылки сохраняют цвета темы.

```lua
require("md_callouts").setup({
  kinds = {
    ["!"] = { icon = "󰀦" },
    ["%"] = false,
    ["#"] = { name = "Tag", icon = "#", theme = "Label" },
    ["?"] = { color = "#f5a97f" },
  },
  icon_space = true,
  reveal = { cursor_line = true, modes = { "i" } },
})
```

## Команды и проверка
- `:MdCallouts enable|disable|toggle` — включить, выключить, переключить (то же, что `enable()` и `disable()`);
- `:[N]MdCallouts inspect` — разбор строки N (по умолчанию курсора): выноска или причина, вид, раскраска, чужие метки;
- `:checkhealth md_callouts` — версия Neovim, принята ли настройка, предупреждение о `color` без `termguicolors`,
  соседи, рисующие на строках выносок.

Символ в настройке пишется без косой; в документе знак, который markdown читает иначе, — с косой: `- \+ текст`.

## Виды по умолчанию
Группа подсветки связана с группой темы (`default = true`): тема пользователя сильнее.

| Символ | Группа | Иконка |
| --- | --- | --- |
| `&` | `MdCalloutNote` | ✎ |
| `?` | `MdCalloutQuestion` | ¿ |
| `!` | `MdCalloutImportant` | ‼ |
| `~` | `MdCalloutMisc` | ◆ |
| `@` | `MdCalloutPerson` | ☺ |
| `$` | `MdCalloutMoney` | ¤ |
| `%` | `MdCalloutPercent` | ‰ |

## Правила
Пункт → место в коде, где правило держится (все пути — под `lua/md_callouts/`).

| Правило | Где держится |
| --- | --- |
| Неверный вид нельзя построить: символ — слово без пробела, таба, CR, LF; имя, иконка и тема проверены; отказ — значением | `domain/kind.lua` (`Kind.new`), `domain/symbol.lua` (`Symbol.check`), `domain/refusal.lua` |
| Текст отказа собирается в одном месте: запись значения — `vim.inspect` | `interface/plugin.lua` (`setup`) |
| Символ — слово целиком; `\` перед пунктуацией ASCII — запись знака (`\+` — символ `+`) | `domain/symbol.lua` (`Symbol.read`) |
| Набор видов: семь по умолчанию со связью с темой (`DiagnosticInfo`, `DiagnosticWarn`, `DiagnosticError`, `Comment`, `Identifier`, `String`, `DiagnosticHint`), поля переопределяются, `false` снимает вид | `domain/kinds.lua` (`Kinds.build`), поле `Kind.theme` |
| Плагин молчит: ни `vim.notify`, ни `echo`; отказ настройки — ошибка вызова `setup` с понятным текстом | `interface/plugin.lua` (`setup`: `error(H.text(refusal), 0)`) |
| Цвет вида — только `#rrggbb` (регистр любой), число; другая запись и лишний ключ вида — отказ `setup` | `domain/kind.lua` (`Kind.new`, поле `color`), `domain/kinds.lua` (`Kinds.build`) |
| Вид с цветом: группа `{ fg }` без `default`, повтор на `ColorScheme`; без цвета — связь с темой с `default`; прежний цвет снимается `:highlight clear` | `infrastructure/highlights.lua` |
| Настройка проверяется в `setup` и становится значениями домена | `domain/options.lua` (`Options.new`), вызов — `interface/plugin.lua` (`setup`) |
| `icon_space` (булево, по умолчанию выкл.): после иконки одна клетка, при включении — две; вторую рисует холст в кадре inline-пробелом (иконка снята по `reveal` — пробела нет), у выноски без текста её нет | `domain/painting.lua` (`Painting.after`), `domain/options.lua`, `infrastructure/marks.lua` (признак), `infrastructure/canvas.lua` (`space`) |
| Пункт — выноска: грамматика CommonMark, не выноски (код, экранирование разметки, нет пробела), один автомат из трёх шагов | `domain/scan.lua` (`scan.line`) → `continue.lua`, `leaf_step.lua`, `opener.lua` (`Marker.read`) |
| Позиция в строке — байт и столбец в клетках (таб — до кратного 4); частично съеденный таб — не код отступом; счёт клеток один | `domain/cells.lua`; столбец — в ответе `continue.containers` и параметрах `leaf_step.continue`, `opener.open` |
| Что не перебивает абзац: пункт без текста после маркера (`\f` и `\v` — тоже не текст, как у commonmark.js), номер не 1, HTML вида 7, код отступом; setext — только при открытом не ленивом абзаце; ленивая строка красится видом абзаца | `domain/marker.lua` (`Marker.interrupts`), `domain/html.lua` (`html.start`), `domain/opener.lua` (`opener.open`: лист и `matched`; `opener.continues`) |
| Пустая строка сразу после пустого пункта закрывает его; признак снимает первый потомок | `domain/container.lua` (`Container.empty`, `Container:filled`), `domain/continue.lua`, `domain/opener.lua` |
| Ширина пункта — от конца префикса родителей, а не от начала строки | `domain/container.lua` (`Container.width`), `domain/marker.lua` (`Marker.width`) |
| Знаки начала блока и конец HTML-блока 1–5 — по одному месту | `domain/starts.lua` (`starts.can_open`: `opener.open` и быстрый путь `scan.line`), `domain/html.lua` (`html.ends`: начало и продолжение) |
| Пробелы в HTML-теге (виды 1, 6, 7) — как у commonmark.js: пробел, таб, `\v`, `\f`, пробелы Юникода; `\r` — обычный знак | `domain/html.lua` (`spaces`) |
| Форма состояния автомата: контейнеры и лист; неизменное состояние переиспользуется | `domain/state.lua`, `domain/container.lua`, `domain/leaf.lua` |
| Цвет — от маркера до конца строки, продолжение — от текста; приоритет ниже tree-sitter | `domain/painting.lua` (поле `color`), считает `scan.line`; приоритет — `infrastructure/marks.lua` |
| Маркер и запись символа — в цвете вида поверх tree-sitter, и когда иконка снята | `application/draw_line.lua` (`draw_line.run`); приоритет — `infrastructure/canvas.lua` (`color`) |
| Закон префикса: состояние строки r зависит от строк 1..r; пересчёт до схождения; ответ — строки, метки которых переставить (правка в конце текста даёт пустой отрезок «до конца буфера») | `domain/state.lua` (`State:equals`), `domain/snapshot.lua` (`Snapshot:rescan`) |
| Правки за такт сливаются в одну покрывающую | `domain/edit.lua` (`Edit:merge`), `infrastructure/watch.lua` |
| Иконка кончается в первой видимой ячейке записи символа — столбец иконок один; остаток записи скрыт, если окно скрывает знаки строки без следа (`conceallevel` 2 и 3), иначе закрыт пробелами и текст не сдвинут; зазор — слот домена | `domain/layout.lua` (`layout.icon`, `layout.gap`); «умеет ли окно скрыть» — `application/port/view.lua` (`hides`), `infrastructure/view.lua`; скрытие — `infrastructure/canvas.lua` |
| Число клеток после иконки — одна функция домена (в #2 — 1) | `domain/painting.lua` (`Painting.after`) |
| Иконка рисуется по окну от якорей, а не из кэша; строка курсора снимает скрытие только в текущем окне, выделение — в своих строках во всех окнах буфера | `application/draw_line.lua` (`draw_line.run`), `application/port/view.lua`, `infrastructure/view.lua` |
| Исходный символ при правке: иконка снята на строке курсора окна и (у текущего окна) во всех строках в режимах из настройки; цвет остаётся; настройка `reveal` проверяется в `setup` | `domain/reveal.lua` (`Reveal.new`, `Reveal:shown`), `application/show_line.lua`, `infrastructure/provider.lua` (`redraw`) |
| Иконка — в группе своего вида, без смешения с подсветкой под ней | `infrastructure/canvas.lua` (`hl_mode = "replace"`) |
| Только свой namespace меток; полная раскраска сначала снимает свои метки | `infrastructure/marks.lua`, `application/paint_buffer.lua` (`full`) |
| Свои группы подсветки, `default = true`, связь с темой — поле вида | `infrastructure/highlights.lua`, `domain/kinds.lua` |
| Повторный `setup`/`FileType`/`:Lazy reload`/`:e`/`:e!` не множат подписок (каждый `attach` — новый номер, прежняя отцепляется; `on_detach` и `on_reload` — один обработчик); `disable` снимает всё | `interface/plugin.lua`, `infrastructure/watch.lua`, `infrastructure/provider.lua` |
| Снимок выгруженного буфера не остаётся в памяти | `interface/plugin.lua` (`BufUnload`), `application/paint_buffer.lua` (`clear`) |
| Кольца: в `domain` и `application` нет `vim`; зависимости только внутрь | `selene-pure.toml` (второй проход `bin/check`), схема `hsa` |
| Команда `:MdCallouts enable\|disable\|toggle` — те же вызовы, что `enable()` и `disable()`; своего флага нет, «включён» читается по подпискам | `interface/command.lua`, `interface/plugin.lua` (`status`) |
| Разбор строки (`:[N]MdCallouts inspect`) и раскраска — одно значение: тот же `Snapshot.scan`; причина «не выноска» — часть значения домена | `domain/diagnosis.lua` (`Diagnosis.of`), `application/inspect_line.lua` |
| Чужие метки строки — по namespace, безымянные по номеру; эфемерные метки соседей API не отдаёт | `infrastructure/neighbours.lua` |
| `:checkhealth md_callouts` — версия Neovim, принята ли настройка (текст отказа последнего `setup`), соседи на строках выносок; только чтение | `health.lua` → `interface/health.lua` |
