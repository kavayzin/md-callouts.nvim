# md-callouts.nvim

Плагин Neovim для markdown: пункт списка с символом после маркера — выноска. Пишешь `- ! купить молоко` —
пункт окрашен цветом вида `!`, на месте символа иконка. Аналог list-callouts в Obsidian.

Дизайн и решения владельца — issue #1. Цель этапа — milestone «1 — Первая версия: пункт с символом».

```bash
bin/check        # инструменты, формат, линтер, тесты
```

## Правила
Пункт → место в коде, где правило держится (все пути — под `lua/md_callouts/`). Тела пока отказывают
«не сделано: шаг N» — каркас #2; места правил стоят.

| Правило | Где держится |
| --- | --- |
| Неверный вид нельзя построить: символ — слово без пробела, таба, CR, LF; имя, иконка и тема проверены; отказ — значением | `domain/kind.lua` (`Kind.new`), `domain/symbol.lua` (`Symbol.check`), `domain/refusal.lua` |
| Текст отказа собирается в одном месте: запись значения — `vim.inspect` | `interface/plugin.lua` (`setup`) |
| Символ — слово целиком; `\` перед пунктуацией ASCII — запись знака (`\+` — символ `+`) | `domain/symbol.lua` (`Symbol.read`) |
| Набор видов: семь по умолчанию со связью с темой, поля переопределяются, `false` снимает вид | `domain/kinds.lua` (`Kinds.build`), поле `Kind.theme` |
| Настройка проверяется в `setup` и становится значениями домена | `domain/options.lua` (`Options.new`), вызов — `interface/plugin.lua` (`setup`) |
| Пункт — выноска: грамматика CommonMark, не выноски (код, экранирование разметки, нет пробела), один автомат из трёх шагов | `domain/scan.lua` (`scan.line`) → `continue.lua`, `leaf_step.lua`, `opener.lua` (`Marker.read`) |
| Форма состояния автомата: контейнеры и лист; неизменное состояние переиспользуется | `domain/state.lua`, `domain/container.lua`, `domain/leaf.lua` |
| Цвет — от маркера до конца строки, продолжение — от текста; приоритет ниже tree-sitter | `domain/painting.lua` (поле `color`), считает `scan.line`; приоритет — `infrastructure/marks.lua` |
| Закон префикса: состояние строки r зависит от строк 1..r; пересчёт до схождения; ответ — строки, метки которых переставить | `domain/state.lua` (`State:equals`), `domain/snapshot.lua` (`Snapshot:rescan`) |
| Правки за такт сливаются в одну покрывающую | `domain/edit.lua` (`Edit:merge`), `infrastructure/watch.lua` |
| Иконка кончается в последней видимой ячейке записи, один пробел до текста, текст не сдвинут; зазор — слот домена | `domain/layout.lua` (`layout.icon`, `layout.gap`) |
| Число клеток после иконки — одна функция домена (в #2 — 1) | `domain/painting.lua` (`Painting.after`) |
| Иконка рисуется по окну от якорей, а не из кэша | `application/draw_line.lua` (`draw_line.run`), `infrastructure/view.lua` |
| Иконка — в группе своего вида, без смешения с подсветкой под ней | `infrastructure/canvas.lua` (`hl_mode = "replace"`) |
| Только свой namespace меток; полная раскраска сначала снимает свои метки | `infrastructure/marks.lua`, `application/paint_buffer.lua` (`full`) |
| Свои группы подсветки, `default = true`, связь с темой — поле вида | `infrastructure/highlights.lua`, `domain/kinds.lua` |
| Повторный `setup`/`FileType`/`:Lazy reload`/`:e!` не множат подписок (каждый `attach` — новый номер, прежняя отцепляется); `disable` снимает всё | `interface/plugin.lua`, `infrastructure/watch.lua`, `infrastructure/provider.lua` |
| Кольца: в `domain` и `application` нет `vim`; зависимости только внутрь | `selene-pure.toml` (второй проход `bin/check`), схема `hsa` |
