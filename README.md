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
| Неверный вид нельзя построить: символ — слово без пробела, таба, CR, LF; имя и иконка проверены | `domain/kind.lua` (`Kind.new`), `domain/symbol.lua` (`Symbol.check`) |
| Символ — слово целиком; `\` перед пунктуацией ASCII — запись знака (`\+` — символ `+`) | `domain/symbol.lua` (`Symbol.read`) |
| Набор видов: семь по умолчанию, поля переопределяются, `false` снимает вид | `domain/kinds.lua` (`Kinds.build`) |
| Настройка проверяется в `setup` и становится значениями домена | `domain/options.lua` (`Options.new`), вызов — `interface/plugin.lua` (`setup`) |
| Пункт — выноска: грамматика CommonMark, не выноски (код, экранирование разметки, нет пробела), один автомат | `domain/scan.lua` (`scan.line`), `domain/state.lua` |
| Цвет — от маркера до конца строки, продолжение — от текста; приоритет ниже tree-sitter | `domain/painting.lua` (поле `color`), считает `scan.line`; приоритет — `infrastructure/marks.lua` |
| Закон префикса: состояние строки r зависит от строк 1..r; пересчёт до схождения | `domain/state.lua` (`State:equals`), `domain/snapshot.lua` (`Snapshot:rescan`) |
| Правки за такт сливаются в одну покрывающую | `domain/edit.lua` (`Edit:merge`), `infrastructure/watch.lua` |
| Иконка кончается в последней видимой ячейке записи, один пробел до текста, текст не сдвинут | `domain/layout.lua` (`layout.icon`) |
| Число клеток после иконки — значение раскраски (в #2 — 1) | `domain/painting.lua` (поле `after`) |
| Иконка рисуется по окну от якорей, а не из кэша | `application/draw_line.lua` (`draw_line.run`), `infrastructure/view.lua` |
| Иконка — в группе своего вида, без смешения с подсветкой под ней | `infrastructure/canvas.lua` (`hl_mode = "replace"`) |
| Только свой namespace меток; чужие метки и опции не трогаем | `infrastructure/marks.lua` |
| Свои группы подсветки, `default = true`, тема сильнее | `infrastructure/highlights.lua` |
| Повторный `setup`/`FileType`/`:Lazy reload` не множат подписок; `disable` снимает всё | `interface/plugin.lua`, `infrastructure/watch.lua` (поколение), `infrastructure/provider.lua` |
| Кольца: в `domain` и `application` нет `vim`; зависимости только внутрь | `selene-pure.toml` (второй проход `bin/check`), схема `hsa` |
