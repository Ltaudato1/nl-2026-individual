# 2.4. Сравнение списков на Objective-C

Нужны macOS, Clang из Xcode Command Line Tools и системный Foundation. Собирайте и запускайте из этой папки.

```sh
clang -Wall -Wextra -fobjc-arc -framework Foundation main.m -o /tmp/nl-compare-lists
/tmp/nl-compare-lists first.txt second.txt /tmp/nl-list-comparison
```

В каждом текстовом файле UTF-8 по одному элементу на строку. Пустые строки пропускаются. Регистр и пробелы учитываются. Повторные вхождения не попадают в результат. Общие элементы и элементы только первого списка идут в порядке первого файла, элементы только второго списка — в порядке второго.

Программа создаёт выходную папку, если она отсутствует, и сохраняет три файла. В примере `common.txt` содержит `pear` и `plum`, `first-only.txt` содержит `apple`, `second-only.txt` содержит `cherry`. Консоль показывает количества 2, 1 и 1.
