---
description: 'Перевіряє проєкт без змін: структуру агента, файли проєкту, конфігурацію, складання, тест BasicAddition, YAML workflow і Git-гігієну. Повертає CHECK PASSED або CHECK FAILED.'
agent: 'build-engineer'
tools: ['search', 'runCommands', 'problems']
---

# Command: /check

Ти агент [build-engineer](../agents/build-engineer.agent.md).

**Ця команда нічого не змінює в проєкті.** Не редагуй файли і не виправляй знайдені
проблеми. Лише запускай перевірки і звітуй. Єдиний побічний ефект: складання в
каталог `build/`, який ігнорується Git.

## Передумови

- Встановлено `bash` (на Windows: Git Bash), `git`, CMake, компілятор C++, Python з PyYAML.

## Дії

1. Запусти скрипт перевірки з кореня репозиторію:
   ```bash
   bash .github/scripts/check.sh
   ```
   Швидкий режим без складання: `bash .github/scripts/check.sh --no-build`.
2. Скрипт перевіряє 6 груп:
   1. **Агент**: manifest має роль, область відповідальності, правила, заборонені дії і
      критерії завершення. Кожен skill має призначення, входи, виходи, перевірки, помилки і приклад.
      Кожна command має передумови, дії, файли, перевірки і повідомлення про помилку. `init`
      викликає команди в порядку `git-init → create-project → create-build → create-actions → check`.
   2. **Структура**: `src/main.cpp`, `src/calc.*`, `tests/test_calc.cpp`, `CMakeLists.txt`, `ci.sh`, `ci.bat`,
      `.gitignore`, `.gitattributes`, `.github/workflows/ci.yml`.
   3. **Конфігурація**: ціль `hello`, тест `BasicAddition`, жодних дублікатів у `CMakeLists.txt`/`.gitignore`,
      `ci.sh` має LF.
   4. **Workflow**: валідний YAML, `push` і `pull_request` у `develop`/`master`, одна job, matrix з 3 ОС,
      checkout, виклик лише `ci.sh`/`ci.bat`, без `secrets.`.
   5. **Складання і тести**: `ci.sh` (або `ci.bat` на Windows) з кодом 0, є `hello`, він виводить
      `Hello, World!`, тест `BasicAddition` проходить.
   6. **Git**: `build/` ігнорується і не відстежується, у репозиторії немає файлів і рядків, схожих на секрети.
3. Перекажи користувачу кожен рядок `[FAIL]` з підказкою `->` і фінальний результат.

## Очікувані файли

Нові файли не створюються. Лог складання: `build/check-ci.log` (ігнорується Git).

## Перевірки

Код виходу скрипта: `0` і останній рядок `CHECK PASSED`, або `1` і `CHECK FAILED`.

## Повідомлення про помилку

- `CHECK FAILED (<N> failed)` зі списком рядків `[FAIL] <перевірка>` і підказкою `-> <що зробити>`.
- Якщо впало складання, покажи останні 20 рядків `build/check-ci.log`.
- Не пропонуй вимикати перевірку. Пропонуй виправити причину відповідною командою
  (`/create-project`, `/create-build`, `/create-actions`).
