---
name: build-and-test
description: 'Створює систему складання CMake, тестову функцію add(), юніт-тест BasicAddition на GoogleTest із запуском через CTest, і скрипти збірки ci.sh / ci.bat, які збирають hello і запускають тести. Використовуй після project-scaffold.'
---

# Skill: build-and-test

## Коли застосовувати

- Команда `/create-build` (крок 3 оркестратора `/init`).
- Немає `CMakeLists.txt`, `src/calc.*`, `tests/test_calc.cpp`, `ci.sh` або `ci.bat`.
- Передумова: виконано `project-scaffold` (існує `src/main.cpp`).

Skill складається з трьох підкроків, які можна виконати окремо:
**(a)** тестова функція → **(b)** CMake + тест → **(c)** скрипти збірки.

## Входи

| Параметр | За замовчуванням | Опис |
|----------|------------------|------|
| `project_name` | `hello` | ім'я виконуваного файлу |
| `cxx_standard` | `17` | стандарт C++ |
| `gtest_version` | `v1.15.2` | тег GoogleTest для `FetchContent` |
| `build_dir` | `build` | каталог складання |
| `config` | `Release` | конфігурація складання |

## Що створює

```
src/calc.h
src/calc.cpp
tests/test_calc.cpp
CMakeLists.txt
ci.sh        (LF, executable)
ci.bat       (CRLF)
```

### (a) `src/calc.h`

```cpp
#pragma once

// Returns the sum of two integers.
int add(int a, int b);
```

### (a) `src/calc.cpp`

```cpp
#include "calc.h"

int add(int a, int b) {
    return a + b;
}
```

### (b) `tests/test_calc.cpp`

```cpp
#include <gtest/gtest.h>

#include "calc.h"

TEST(CalcTest, BasicAddition) {
    EXPECT_EQ(add(2, 3), 5);
    EXPECT_EQ(add(-1, 1), 0);
}
```

### (b) `CMakeLists.txt`

```cmake
cmake_minimum_required(VERSION 3.16)
project(hello VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Put executables in build/bin on every platform.
# The empty generator expression stops multi-config generators (Visual Studio, Xcode)
# from adding a Release/ or Debug/ subdirectory.
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin$<0:>")

add_library(calc STATIC src/calc.cpp)
target_include_directories(calc PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/src")

add_executable(hello src/main.cpp)
target_link_libraries(hello PRIVATE calc)

option(HELLO_BUILD_TESTS "Build unit tests" ON)

if(HELLO_BUILD_TESTS)
  enable_testing()

  include(FetchContent)
  FetchContent_Declare(
    googletest
    URL https://github.com/google/googletest/archive/refs/tags/v1.15.2.zip
    # FALSE: extracted files get the current time. TRUE fails on exFAT/FAT drives
    # with "Can't restore time" and also breaks rebuilds when the URL changes.
    DOWNLOAD_EXTRACT_TIMESTAMP FALSE
  )
  # Use the same C runtime as the project on Windows (MSVC).
  set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)
  set(INSTALL_GTEST OFF CACHE BOOL "" FORCE)
  FetchContent_MakeAvailable(googletest)

  add_executable(unit_tests tests/test_calc.cpp)
  target_link_libraries(unit_tests PRIVATE calc GTest::gtest_main)

  include(GoogleTest)
  gtest_discover_tests(unit_tests)

  # Smoke test: the hello executable runs and prints the greeting.
  add_test(NAME HelloRuns COMMAND hello)
  set_tests_properties(HelloRuns PROPERTIES PASS_REGULAR_EXPRESSION "Hello, World!")
endif()
```

### (c) `ci.sh`

```bash
#!/usr/bin/env bash
# Configure, build and test the project (Linux / macOS / Git Bash).
set -euo pipefail

cd "$(dirname "$0")"

BUILD_DIR="${BUILD_DIR:-build}"
CONFIG="${CONFIG:-Release}"

echo "== Configure =="
cmake -S . -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE="$CONFIG"

echo "== Build =="
cmake --build "$BUILD_DIR" --config "$CONFIG" --parallel

echo "== Test =="
ctest --test-dir "$BUILD_DIR" -C "$CONFIG" --output-on-failure

echo "== Run hello =="
HELLO="$BUILD_DIR/bin/hello"
[ -x "$HELLO" ] || HELLO="$BUILD_DIR/bin/hello.exe"
"$HELLO"

echo "CI PASSED"
```

### (c) `ci.bat`

```bat
@echo off
rem Configure, build and test the project (Windows).
setlocal

cd /d "%~dp0"

if "%BUILD_DIR%"=="" set "BUILD_DIR=build"
if "%CONFIG%"=="" set "CONFIG=Release"

echo == Configure ==
cmake -S . -B "%BUILD_DIR%" -DCMAKE_BUILD_TYPE=%CONFIG% || exit /b 1

echo == Build ==
cmake --build "%BUILD_DIR%" --config %CONFIG% --parallel || exit /b 1

echo == Test ==
ctest --test-dir "%BUILD_DIR%" -C %CONFIG% --output-on-failure || exit /b 1

echo == Run hello ==
"%BUILD_DIR%\bin\hello.exe" || exit /b 1

echo CI PASSED
exit /b 0
```

## Алгоритм

1. Перевір передумову: існує `src/main.cpp`. Якщо ні, помилка `SCAFFOLD_MISSING`.
2. Для кожного файлу з переліку діє правило ідемпотентності: немає → `created`,
   збігається → `unchanged`, відрізняється → показати diff і запитати.
3. У `CMakeLists.txt`, який уже існує, не додавай повторно `add_executable(hello`,
   `FetchContent_Declare(googletest` чи `gtest_discover_tests`. Перевір їх через пошук рядка.
4. Біт виконання для `ci.sh`: на Linux/macOS виконай `chmod +x ci.sh`. В індекс Git файл
   сам не додавай, бо `git add` робить користувач. Після того як користувач додасть `ci.sh`
   у Git, нагадай виконати `git update-index --chmod=+x ci.sh` перед комітом. Workflow
   додатково робить `chmod +x ci.sh`, тому CI не залежить від цього біта.
5. Запусти скрипт збірки: `./ci.sh` (Linux/macOS/Git Bash) або `.\ci.bat` (Windows cmd;
   саме з `.\`, бо при `NoDefaultCurrentDirectoryInExePath=1` cmd не знаходить `ci.bat` без шляху).

## Перевірка результату

| Перевірка | Команда | Очікування |
|-----------|---------|------------|
| Складання і тести | `./ci.sh` або `.\ci.bat` | код 0, останній рядок `CI PASSED` |
| Виконуваний файл | `build/bin/hello` (`build\bin\hello.exe`) | виводить `Hello, World!` |
| Тест BasicAddition | `ctest --test-dir build -C Release -R BasicAddition -V` | `CalcTest.BasicAddition ... Passed` |
| Список тестів | `ctest --test-dir build -C Release -N` | є `CalcTest.BasicAddition` і `HelloRuns` |
| build/ не в Git | `git status --porcelain build` | порожній вивід |

## Що робити при помилці

| Симптом | Ймовірна причина | Дія |
|---------|------------------|-----|
| `cmake: command not found` | CMake не встановлено чи не в PATH | Зупинись, попроси встановити CMake ≥ 3.16. |
| `No CMAKE_CXX_COMPILER could be found` | немає компілятора | Linux: `g++`, macOS: Xcode CLT, Windows: VS Build Tools з C++. |
| Помилка завантаження googletest | немає мережі чи проксі | Повідом, повтори пізніше. Не вимикай тести мовчки. |
| `Can't restore time` / `Extract of ... failed` | `DOWNLOAD_EXTRACT_TIMESTAMP TRUE` на диску exFAT/FAT | Використай `DOWNLOAD_EXTRACT_TIMESTAMP FALSE` (як у шаблоні), видали лише `build/` і повтори збірку. |
| `calc.h: No such file` | не виконано підкрок (a) | Виконай (a), повтори складання. |
| `ci.sh: /usr/bin/env: 'bash\r'` | CRLF у `ci.sh` | Перевір `.gitattributes` (`*.sh eol=lf`), перетвори файл у LF. |
| Тест `BasicAddition` Failed | помилка в `add()` | Покажи вивід `ctest --output-on-failure`. Виправ код, а не тест. |

## Приклад

**Вхід:** `project_name=hello`, `gtest_version=v1.15.2`, каркас від `project-scaffold`.

**Очікуваний результат (фрагмент виводу `ci.sh`):**

```
== Test ==
    Start 1: CalcTest.BasicAddition
1/2 Test #1: CalcTest.BasicAddition ...........   Passed    0.01 sec
    Start 2: HelloRuns
2/2 Test #2: HelloRuns ........................   Passed    0.01 sec
100% tests passed, 0 tests failed out of 2
== Run hello ==
Hello, World!
2 + 3 = 5
CI PASSED
```

**Типовий сценарій помилки:** на Windows генератор Visual Studio кладе файли в
`build/Release/hello.exe`, і `ci.bat` не знаходить `build\bin\hello.exe`
(`The system cannot find the path specified`). Причина: у `CMakeLists.txt` відсутній
рядок `CMAKE_RUNTIME_OUTPUT_DIRECTORY ... bin$<0:>`. Виправлення: додати рядок
з шаблону, видалити лише `build/` і повторити `ci.bat`.
