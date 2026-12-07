---
name: project-scaffold
description: 'Створює мінімальний кросплатформний C++ Hello World: структуру каталогів src/, tests/, docs/, файл src/main.cpp, .gitignore і .gitattributes. Використовуй, коли проєкту ще немає або треба відновити відсутні файли каркасу.'
---

# Skill: project-scaffold

## Коли застосовувати

- Команда `/create-project` (або крок 2 оркестратора `/init`).
- У репозиторії немає `src/main.cpp`, `.gitignore` чи каталогів `src/`, `tests/`, `docs/`.
- Не застосовуй для створення системи складання чи тестів. Це робить skill `build-and-test`.

## Входи

| Параметр | Значення за замовчуванням | Опис |
|----------|---------------------------|------|
| `language` | `C++` | мова проєкту; підтримується лише `C++` (варіант 1) |
| `project_name` | `hello` | назва проєкту і виконуваного файлу |
| `root` | корінь репозиторію | каталог, у якому створюється структура |

Якщо `language` не `C++`, зупинись з помилкою `UNSUPPORTED_LANGUAGE`.

## Що створює

```
src/
  main.cpp
tests/            (порожній; файли додає build-and-test)
docs/
.gitignore
.gitattributes
```

Порожній каталог Git не відстежує, тому `tests/` фактично з'явиться разом із
`tests/test_calc.cpp` на кроці `build-and-test`.

### `src/main.cpp`

```cpp
#include <iostream>

#include "calc.h"

int main() {
    std::cout << "Hello, World!" << std::endl;
    std::cout << "2 + 3 = " << add(2, 3) << std::endl;
    return 0;
}
```

`calc.h` створює skill `build-and-test`. Тому `main.cpp` компілюється лише після обох
кроків. Це очікувано, і перевірку компіляції виконує `/check`.

### `.gitignore` (обов'язкові рядки)

```gitignore
# Build output
build/
out/
cmake-build-*/
CMakeFiles/
CMakeCache.txt
Testing/

# IDE and caches
.vs/
.idea/
.cache/
*.log

# Secrets and tokens (never commit)
.env
.env.*
*.pem
*.key
*.p12
*.pfx
*.token
secrets/

# Local run results
ci-local*.txt
```

### `.gitattributes`

```gitattributes
* text=auto
*.sh  text eol=lf
*.bat text eol=crlf
```

Без цього на Windows з `core.autocrlf=true` файл `ci.sh` отримає CRLF і впаде в bash.

## Алгоритм

1. Перевір, що поточний каталог є коренем Git-репозиторію (`git rev-parse --show-toplevel`).
2. Створи відсутні каталоги `src/`, `tests/`, `docs/`.
3. Для `src/main.cpp` і `.gitattributes`: файлу немає, тож створи з шаблону (`created`).
   Файл збігається з шаблоном: `unchanged`. Файл відрізняється: покажи diff і запитай користувача.
4. Для `.gitignore`: якщо файлу немає, створи з шаблону. Якщо є, допиши в кінець **лише ті
   рядки шаблону, яких ще немає** (порівняння по рядках без пробілів на краях). Дублікатів не додавай.
5. Не змінюй `README.md`, якщо він уже містить дані студента.

## Перевірка результату

```bash
test -f src/main.cpp && grep -q "Hello, World!" src/main.cpp
test -f .gitignore && grep -qx "build/" .gitignore
git check-ignore -q build/ && echo "build/ ignored"
```

На Windows (PowerShell):

```powershell
Test-Path src/main.cpp; Select-String -Path src/main.cpp -Pattern "Hello, World!"
git check-ignore build/
```

Команда запуску проєкту, яку має повідомити skill: `./build/bin/hello`
(Windows: `build\bin\hello.exe`). Вона з'явиться після `build-and-test`.

## Що робити при помилці

| Ситуація | Дія |
|----------|-----|
| Не Git-репозиторій | Зупинись, порадь запустити `/git-init`. |
| `src/main.cpp` існує з іншим вмістом | Не перезаписуй. Покажи diff і чекай рішення. |
| Немає прав на запис | Зупинись, виведи шлях і текст помилки ОС. |
| `language` ≠ C++ | Помилка `UNSUPPORTED_LANGUAGE`, файли не створюй. |

## Приклад

**Вхід:** `language=C++`, `project_name=hello`, порожній репозиторій лише з `README.md`.

**Очікуваний результат:**

```
project-scaffold:
  src/          created
  tests/        created
  docs/         created
  src/main.cpp  created
  .gitignore    created
  .gitattributes created
verify: main.cpp contains "Hello, World!" ... OK
verify: build/ is ignored ................... OK
```

Повторний запуск: усі рядки мають статус `unchanged`, у `.gitignore` нових рядків немає.

**Типовий сценарій помилки:** користувач уже має `.gitignore` з рядком `/build`
(з початковою косою). Наївне додавання дало б і `/build`, і `build/`. Правильна поведінка:
додати `build/` (воно ігнорує `build` на будь-якому рівні, що потрібно для CI). Перевірити
`git check-ignore -q build/`. Інші рядки шаблону додати лише ті, яких бракує.
