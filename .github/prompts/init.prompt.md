---
description: 'Оркестратор: послідовно запускає /git-init, /create-project, /create-build, /create-actions і /check. Зупиняється на першій помилці і не вважає роботу завершеною без CHECK PASSED.'
agent: 'build-engineer'
tools: ['search', 'edit', 'runCommands', 'problems', 'changes']
---

# Command: /init (orchestrator)

Ти агент [build-engineer](../agents/build-engineer.agent.md). Відтвори повний проєкт,
виконавши команди **строго в такому порядку**. Кожну команду виконуй так, як описано в
її prompt-файлі, і кожну прочитай перед виконанням.

## Передумови

- Відкрито корінь репозиторію (гілка `develop` з агентом, або нова гілка `feature/...` від неї).
- Встановлено `git`, `bash`, CMake ≥ 3.16, компілятор C++, Python з PyYAML (для `/check`).
- Робоче дерево без незбережених змін у `src/`, `tests/`, `CMakeLists.txt`, `ci.*`
  (`git status --short`). Якщо зміни є, зупинись і запитай користувача.

## Дії

### Крок 1. `/git-init`
Виконай [git-init.prompt.md](git-init.prompt.md).
Передай далі: корінь репозиторію, поточну гілку, статус `.gitignore`.

### Крок 2. `/create-project`
Виконай [create-project.prompt.md](create-project.prompt.md).
Передай далі: список створених файлів каркасу і шлях до `src/main.cpp`.

### Крок 3. `/create-build`
Виконай [create-build.prompt.md](create-build.prompt.md).
Передай далі: каталог складання `build`, конфігурацію `Release`, шлях до `hello`, результат тестів.

### Крок 4. `/create-actions`
Виконай [create-actions.prompt.md](create-actions.prompt.md).
Передай далі: шлях до `ci.yml` і результат перевірки YAML.

### Крок 5. `/check`
Виконай [check.prompt.md](check.prompt.md), тобто `bash .github/scripts/check.sh`.

## Правила оркестрації

1. **Stop on first failure.** Якщо крок закінчився `FAILED`, не запускай наступні
   кроки. Виведи звіт із причиною і запропонуй, яку команду запустити після виправлення.
2. **Без успіху без перевірок.** Результат `/init` дорівнює `INIT OK` лише якщо крок 5
   повернув `CHECK PASSED`. Інакше `INIT FAILED`.
3. **Ідемпотентність.** Повторний `/init` не перезаписує існуючі файли, що збігаються з шаблонами
   (`unchanged`), не дублює рядки `.gitignore`, цілі CMake і job у `ci.yml`. На файли
   з іншим вмістом показує diff і питає.
4. **Без Git-операцій запису.** `/init` не виконує `git add`, `git commit`, `git push`, не
   перемикає і не створює гілки. Коміти робить користувач або окремий запит.

## Очікувані файли

`.gitignore`, `.gitattributes`, `src/main.cpp`, `src/calc.h`, `src/calc.cpp`, `tests/test_calc.cpp`,
`CMakeLists.txt`, `ci.sh`, `ci.bat`, `.github/workflows/ci.yml`.

## Перевірки

Звіт у кінці:

```
| Крок | Команда         | Статус | Файли                              |
|------|-----------------|--------|------------------------------------|
| 1    | /git-init       | OK     | .gitignore: created               |
| 2    | /create-project | OK     | src/main.cpp: created ...          |
| 3    | /create-build   | OK     | CMakeLists.txt: created ...; CI PASSED |
| 4    | /create-actions | OK     | ci.yml: created; YAML OK           |
| 5    | /check          | OK     | CHECK PASSED (N passed, 0 failed)  |
INIT OK
```

## Повідомлення про помилку

```
INIT FAILED at step <N> (<команда>): <код помилки>
<ключові рядки виводу>
Next: <що виправити> і повторити /<команда> або /init
```
