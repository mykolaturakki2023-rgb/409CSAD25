# Архітектура AI-агента build-engineer

## 1. Які проблеми вирішує агент

| Проблема | Як вирішує агент |
|----------|------------------|
| Ручне створення каркасу C++-проєкту займає час і призводить до різних структур | skill `project-scaffold` з фіксованими шаблонами |
| CMake + GoogleTest на трьох ОС налаштовують з помилками (CRT на MSVC, шляхи до exe, Release/Debug) | skill `build-and-test`: `FetchContent`, `gtest_force_shared_crt`, єдиний `build/bin` |
| CI розходиться з локальною збіркою | `ci.yml` лише викликає `ci.sh` / `ci.bat`, які запускаються і локально |
| AI може «вигадати» успіх | `/check` реально збирає і запускає тести. `/init` не вважається успішним без `CHECK PASSED` |
| AI може зробити небезпечну дію | manifest забороняє видалення, force push, push і PR без підтвердження, секрети |
| Повторний запуск ламає або дублює файли | правило ідемпотентності (`created` / `unchanged` / diff і питання) |

## 2. Компоненти

```
                         ┌─────────────────────────────────────┐
                         │  build-engineer.agent.md (manifest) │
                         │  роль · правила · заборони · DoD    │
                         └──────────────────┬──────────────────┘
                                            │ всі команди виконуються в ролі агента
 ┌───────────────────────────── /init (orchestrator) ─────────────────────────────┐
 │ 1 /git-init ──► 2 /create-project ──► 3 /create-build ──► 4 /create-actions ──► 5 /check
 └──────────────────────│──────────────────────│────────────────────│───────────────│───┘
                        ▼                      ▼                    ▼               ▼
              skill project-scaffold   skill build-and-test   skill github-actions  .github/scripts/check.sh
              (.gitignore також          (+ запуск ci.sh/ci.bat)                     (лише читає проєкт)
               використовує git-init)
```

### Skills

| Skill | Входи | Виходи | Перевірка |
|-------|-------|--------|-----------|
| `project-scaffold` | `language=C++`, `project_name=hello` | `src/main.cpp`, `.gitignore`, `.gitattributes`, `src/ tests/ docs/` | `main.cpp` містить `Hello, World!`, `build/` ігнорується |
| `build-and-test` | `cxx_standard`, `gtest_version`, `build_dir`, `config` | `CMakeLists.txt`, `src/calc.*`, `tests/test_calc.cpp`, `ci.sh`, `ci.bat` | `ci.sh`/`ci.bat` з кодом 0, `hello` працює, `BasicAddition` Passed |
| `github-actions` | `branches`, `os_matrix`, скрипти | `.github/workflows/ci.yml` | валідний YAML, 3 ОС, тригери, без secrets, лише скрипти |

### Commands

| Command | Що робить | Змінює файли? |
|---------|-----------|---------------|
| `/git-init` | перевіряє репозиторій, доповнює `.gitignore`, показує стан Git | лише `.gitignore`, `.gitattributes` |
| `/create-project` | викликає `project-scaffold` | так |
| `/create-build` | викликає `build-and-test`, запускає збірку | так (+ `build/`) |
| `/create-actions` | викликає `github-actions` | так |
| `/check` | 6 груп перевірок через `check.sh` | ні (лише `build/`) |
| `/init` | оркестратор кроків 1–5 | так, через команди |

## 3. Дані між етапами

| Від → до | Що передається |
|----------|----------------|
| `/git-init` → `/create-project` | корінь репозиторію, поточна гілка, статус `.gitignore` |
| `/create-project` → `/create-build` | список файлів каркасу, шлях до `src/main.cpp` (передумова) |
| `/create-build` → `/create-actions` | `build_dir=build`, `config=Release`, шлях `build/bin/hello`, результат тестів, наявність `ci.sh`/`ci.bat` |
| `/create-actions` → `/check` | шлях до `ci.yml`, результат перевірки YAML |
| `/check` → `/init` | `CHECK PASSED` / `CHECK FAILED (N)` і список `[FAIL]` |

Кожна команда закінчується рядком `<command>: OK` або `<command>: FAILED (<код>)`.
Цей рядок є сигналом для оркестратора.

## 4. Обробка помилок оркестратором

1. **Stop on first failure:** після першого `FAILED` наступні кроки не запускаються.
2. Звіт `INIT FAILED at step N (<command>): <код>`, ключові рядки виводу і `Next:` з порадою.
3. `INIT OK` лише при `CHECK PASSED`. Без реальної збірки і тестів успіху немає.
4. Конфлікт файлів (існує з іншим вмістом) не перезаписується. Агент показує diff і питає.
5. Агент не виконує `git add/commit/push`, не створює PR і не видаляє файли поза `build/`.

Коди помилок: `GIT_NOT_FOUND`, `NOT_A_GIT_REPO`, `UNSUPPORTED_LANGUAGE`, `FILE_CONFLICT`,
`SCAFFOLD_MISSING`, `TOOLCHAIN_MISSING`, `BUILD_FAILED`, `TEST_FAILED`, `SCRIPTS_MISSING`,
`YAML_INVALID`, `PYYAML_MISSING`.

## 5. Що перевіряє `/check`

| Група | Приклади перевірок |
|-------|--------------------|
| 1. Агент | розділи manifest, 6 розділів кожного skill, 5 розділів кожної command, порядок кроків `init` |
| 2. Структура | наявність усіх файлів проєкту |
| 3. Конфігурація | ціль `hello`, тест `BasicAddition`, без дублікатів `FetchContent_Declare` і `build/`, LF у `ci.sh` |
| 4. Workflow | YAML, `push`+`pull_request` → `develop`/`master`, 1 job, 3 ОС, checkout, без `cmake`/`ctest`/`secrets` |
| 5. Збірка | `ci.sh`/`ci.bat` з кодом 0, `hello` існує і друкує `Hello, World!`, `BasicAddition` Passed |
| 6. Git | `build/` ігнорується і не відстежується, немає файлів і рядків, схожих на секрети |

## 6. Відповідність файлів методичці

Використано формат **GitHub Copilot (VS Code)**: custom agent `*.agent.md`, prompt files
`*.prompt.md`, agent skills `.github/skills/<name>/SKILL.md`. Назви файлів збігаються з
рекомендованою структурою. Відмінності:

| Файл | Роль за методичкою | Примітка |
|------|--------------------|----------|
| `.github/agents/build-engineer.agent.md` | agent manifest | формат Copilot custom agent (frontmatter `description`, `tools`) |
| `.github/prompts/*.prompt.md` | commands | у Copilot це prompt files, викликаються як `/назва`. Frontmatter `agent: build-engineer` |
| `.github/prompts/init.prompt.md` | orchestrator | посилається на інші prompt files через Markdown-посилання |
| `.github/skills/*/SKILL.md` | skills | формат Copilot Agent Skills (frontmatter `name`, `description`) |
| `.github/scripts/check.sh` | **додатково** | виконувана частина `/check`, щоб перевірки були детерміновані й однакові при кожному запуску |
| `ci.sh`, `ci.bat` | скрипти збірки | їх викликає `ci.yml` |
| `.gitattributes` | **додатково** | фіксує LF для `*.sh` і CRLF для `*.bat` |
| `docs/ai-log.md` | журнал AI | вимога розділу 6 (етап 6) методички |

## 7. Обмеження агента

- Підтримується лише варіант 1 (C++/CMake/GoogleTest).
- Для GoogleTest потрібен доступ до github.com (FetchContent).
- `/check` потребує `bash` (на Windows Git Bash) і PyYAML.
- Результат GitHub Actions агент не перевіряє сам, бо не пушить. Це робить користувач.
- Агент виконує інструкції LLM. Детермінованість забезпечують шаблони в skills і `check.sh`,
  але користувач має переглядати diff перед комітом.
