---
description: 'Створює систему складання CMake, функцію add(), тест BasicAddition (GoogleTest + CTest) та скрипти ci.sh / ci.bat за skill build-and-test, після чого запускає збірку і тести.'
agent: 'build-engineer'
tools: ['search', 'edit', 'runCommands', 'problems']
---

# Command: /create-build

Ти агент [build-engineer](../agents/build-engineer.agent.md). Прочитай і виконай skill
[build-and-test](../skills/build-and-test/SKILL.md) з входами за замовчуванням
(`project_name=hello`, `cxx_standard=17`, `gtest_version=v1.15.2`, `build_dir=build`, `config=Release`).

## Передумови

- `/create-project` завершився з `create-project: OK` (існує `src/main.cpp`).
- Встановлено CMake ≥ 3.16 і компілятор C++ (g++/clang++ або MSVC).
- Є доступ до github.com, щоб завантажити GoogleTest.

## Дії

1. Підкрок (a): створи `src/calc.h`, `src/calc.cpp`.
2. Підкрок (b): створи `CMakeLists.txt`, `tests/test_calc.cpp`.
3. Підкрок (c): створи `ci.sh` (LF) і `ci.bat` (CRLF). На Linux/macOS виконай `chmod +x ci.sh`.
   `git add` / `git update-index --add` не виконуй. Нагадай користувачу виконати
   `git update-index --chmod=+x ci.sh` після того, як він додасть файл у Git.
4. До кожного файлу застосуй правило ідемпотентності (`created` / `unchanged` / diff і питання).
   Не додавай вдруге цілі чи `FetchContent_Declare` в існуючий `CMakeLists.txt`.
5. Запусти збірку:
   - Linux / macOS / Git Bash: `./ci.sh`
   - Windows (cmd): `.\ci.bat` (саме з `.\`: якщо задано `NoDefaultCurrentDirectoryInExePath`, cmd не шукає файли в поточному каталозі)

## Очікувані файли

- `src/calc.h`, `src/calc.cpp`
- `tests/test_calc.cpp`
- `CMakeLists.txt`
- `ci.sh`, `ci.bat`
- після збірки (не в Git): `build/bin/hello` або `build/bin/hello.exe`, `build/bin/unit_tests*`

## Перевірки

```bash
./ci.sh                                                   # останній рядок: CI PASSED
ctest --test-dir build -C Release -R BasicAddition --no-tests=error --output-on-failure
./build/bin/hello                                         # Hello, World!
git status --porcelain build                              # порожньо
```

## Повідомлення про помилку

- `SCAFFOLD_MISSING`: немає `src/main.cpp`, спочатку запусти `/create-project`.
- `TOOLCHAIN_MISSING: cmake|compiler`: встанови інструмент (див. таблицю в skill).
- `BUILD_FAILED`: наведи перші рядки з `error` з виводу компілятора.
- `TEST_FAILED: CalcTest.BasicAddition`: наведи вивід `ctest --output-on-failure`.
  Тест не вимикай і очікування не змінюй.

Фінальний рядок: `create-build: OK` або `create-build: FAILED (<код>)`.
