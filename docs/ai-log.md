# Журнал взаємодії з AI

| Поле | Значення |
|------|----------|
| Студент | Турак Микола Ігорович, КІ-409, варіант 1 (№25 у списку) |
| AI-інструменти | Claude Code (Claude Opus 5.5) у VS Code: проєктування і генерація файлів агента у форматі GitHub Copilot, перший запуск `/init`. GitHub Copilot Chat (агент build-engineer): відтворення через `/init` |
| Дата | 2026-12-08 |

Робота виконувалась етапами. Після кожного етапу AI показував результат, а студент
підтверджував перехід до наступного.

## Етап 1. Аналіз і manifest

**Запит:** лабораторна з методичкою (PDF) і переліком вимог: формат GitHub Copilot,
етапи з підтвердженням, без push і PR без дозволу.

**Відповіді і рішення:**
- AI перевірив репозиторій: гілки `main`, `lab1`, remote `409CSAD25`. `README.md` був у
  UTF-16 (Git вважав його бінарним), тож AI переписав його в UTF-8.
- Номер варіанту в запиті лишився шаблоном `{номер варіанту}`. AI **запитав**, а не вгадував.
  Відповідь: №25. Обчислення `(25 − 1) mod 6 + 1 = 1` дає C++ / CMake / GoogleTest + CTest.
- Узгоджено: `develop` і `feature/lab1-agent` від `main`.
- Створено `build-engineer.agent.md`: роль, фіксовані параметри, область
  відповідальності, правила ідемпотентності, заборонені дії, критерії завершення.

## Етап 2. Skills

**Запит:** «так, давай етап 2».

**Рішення:**
- Шаблони всіх файлів записано **всередині SKILL.md**, щоб `/init` на `develop`
  відтворював байт-у-байт той самий результат, що й у `feature`.
- `hello` кладеться в `build/bin` на всіх ОС (`CMAKE_RUNTIME_OUTPUT_DIRECTORY ... bin$<0:>`),
  щоб `ci.sh`, `ci.bat` і upload-artifact мали один шлях.
- Додано `.gitattributes` (`*.sh eol=lf`), бо на Windows з `core.autocrlf=true` `ci.sh`
  інакше отримує CRLF.
- У тригери CI до `develop`/`master` додано `main`, бо це гілка за замовчуванням репозиторію.
  Рішення винесено на підтвердження студенту.

## Етап 3. Commands і оркестратор

**Рішення:**
- 6 prompt files з однаковими розділами: передумови, дії, очікувані файли, перевірки,
  повідомлення про помилку. Кожна команда закінчується рядком `<cmd>: OK|FAILED`.
- Логіку `/check` винесено в `.github/scripts/check.sh` (110 перевірок у 6 групах), щоб
  перевірки не залежали від того, як LLM інтерпретує текст.
- Пробний `check.sh --no-build` на гілці лише з агентом дав `84 passed, 22 failed`. Група
  «агент» пройшла повністю, впали лише відсутні файли проєкту. Отже, скрипт розрізняє стани.

## Етап 4. Запуск `/init`, помилки і виправлення

Принцип: помилку виправляли **в інструкціях агента** (skill, command), а потім заново
генерували результат. Згенерований файл вручну не латали.

### Помилка 1. GoogleTest не розпаковується (`Can't restore time`)

```
CUSTOMBUILD : CMake error : Problem with archive_write_finish_entry(): Can't restore time
CMake Error ... Extract of '.../v1.15.2.zip' failed
-- Configuring incomplete, errors occurred!
```

- **Діагностика:** `Get-Volume D` показав файлову систему **exFAT**. При
  `DOWNLOAD_EXTRACT_TIMESTAMP TRUE` CMake намагається виставити файлам часові мітки з архіву,
  а на exFAT це не вдається.
- **Виправлення:** у шаблоні skill `build-and-test` `TRUE` замінено на `FALSE`. Це також
  рекомендована поведінка CMake (політика CMP0135). У таблицю помилок skill додано рядок про
  цей симптом. `CMakeLists.txt` згенеровано заново, видалено лише `build/`.
- **Результат:** `100% tests passed, 0 tests failed out of 2`, `CI PASSED`.

### Помилка 2. `'ci.bat' is not recognized as an internal or external command`

- **Діагностика:** у середовищі встановлено `NoDefaultCurrentDirectoryInExePath=1`, тож cmd
  не шукає `ci.bat` у поточному каталозі без явного шляху.
- **Виправлення:** у skill `github-actions` (шаблон `ci.yml`), skill `build-and-test`,
  command `create-build` і `check.sh` виклик замінено на `.\ci.bat`.
- **Результат:** `cmd /c ".\ci.bat"` дав код 0 і `CI PASSED`.

### Помилка 3. Суперечність між інструкціями

- Skill `build-and-test` вимагав `git update-index --add --chmod=+x ci.sh`. Опція `--add`
  додає файл в індекс, а `/init` забороняє `git add`.
- **Виправлення:** правило переписано в manifest, skill і command. Біт виконання ставиться
  після того, як користувач сам додав файл (`git update-index --chmod=+x ci.sh`). У CI
  `chmod +x ci.sh` робить workflow.

### Помилка 4 (самого AI). Пошкоджена заміна через `sed`

- Під час масової заміни `ci.bat` на `.\ci.bat` через `sed` послідовність `\c` перетворилась
  на символ табуляції, і вийшло `.<TAB>.bat`.
- **Як виявлено:** вивід `grep` не показав очікуваних рядків, а `grep -P '\t' | cat -A`
  показав `^I`.
- **Виправлення:** заміна через Python з явною перевіркою, що табуляцій не лишилось.
  Висновок: для заміни рядків зі зворотною косою не використовувати `sed`.

### Перевірки після виправлень

| Перевірка | Результат |
|-----------|-----------|
| `bash .github/scripts/check.sh` | `Passed: 110, Failed: 0`, `CHECK PASSED` |
| `build/bin/hello.exe` | `Hello, World!`, `2 + 3 = 5` |
| `CalcTest.BasicAddition`, `HelloRuns` | Passed, Passed |
| `git status --ignored` | `!! build/`: не під контролем Git |
| Порівняння 10 файлів із шаблонами skills | усі `unchanged`, повторний `/init` нічого не змінює |

### Навмисно зламана перевірка

У `src/calc.cpp` `return a + b;` замінено на `return a - b;`:

```
[FAIL] build + tests via 'cmd //c .\ci.bat'
       | [  FAILED  ] CalcTest.BasicAddition
       | 50% tests passed, 1 tests failed out of 2
[FAIL] unit test BasicAddition passes
Passed: 108, Failed: 2
CHECK FAILED (2 failed)
```

Після відновлення: `Passed: 110, Failed: 0`, `CHECK PASSED`.

## Етап 5. Документація

Створено `docs/usage.md` (точні команди), `docs/architecture.md` (схема, дані між етапами,
обробка помилок, відповідність файлів методичці) і цей журнал.

## Етап 6. Коміти

План комітів AI запропонував окремо, і студент його підтвердив:

| Гілка | Коміт |
|-------|-------|
| `develop` | `docs: rewrite README in UTF-8 with student info and agent usage` |
| `develop` | `agent: add build-engineer manifest` |
| `develop` | `agent: add skills project-scaffold, build-and-test, github-actions` |
| `develop` | `agent: add commands, init orchestrator and check script` |
| `feature/lab1-agent` | `project: add C++ Hello World, CMake build, BasicAddition test and ci scripts` |
| `feature/lab1-agent` | `ci: add GitHub Actions workflow for ubuntu, windows and macos` |
| `feature/lab1-agent` | `docs: add architecture, usage and AI interaction log` |

`ci.sh` і `.github/scripts/check.sh` збережено з режимом `100755` і LF.

## Демонстрація: `/init` у GitHub Copilot Chat

Студент запустив агента build-engineer і команду `/init` у Copilot Chat на гілці
`demo/init`, створеній від `develop`. Після запуску AI порівняв згенеровані Copilot файли з
гілкою `feature/lab1-agent`:

| Файл | Результат |
|------|-----------|
| `.gitignore`, `CMakeLists.txt`, `ci.sh`, `ci.bat` | ідентичні |
| `src/main.cpp`, `src/calc.h`, `src/calc.cpp` | ідентичні |
| `tests/test_calc.cpp`, `.github/workflows/ci.yml` | ідентичні |

Отже, агент на `develop` відтворює результат гілки `feature`, як вимагає методичка.

### Помилка 5. Колізія назви `/init` з вбудованою командою Copilot

- Крім файлів проєкту, з'явився `.github/copilot-instructions.md`. Наш агент його не
  створює. Цей файл генерує **вбудована** команда Copilot Chat `/init` («згенерувати
  інструкції для робочого простору»), і її назва збігається з нашим оркестратором.
- Згенерований файл описує репозиторій у стані `develop` (до створення проєкту), тож вбудована
  команда спрацювала до або разом із нашим `/init`.
- **Рішення:** файл не комітимо, бо він не належить до результату агента. Щоб у Copilot завжди
  викликався саме оркестратор, треба вибрати агента build-engineer і вибрати `/init` із
  позначкою prompt file у підказці. Можливе покращення на майбутнє: перейменувати оркестратор
  на `/init-project`.

## Етап 7. Push, pull request і GitHub Actions

- Гілки `develop` і `feature/lab1-agent` запушено в `origin` після підтвердження студента.
- Перша спроба створити PR у браузері дала `Validation failed: must be a collaborator`: у
  браузері був відкритий інший GitHub-акаунт, не власник репозиторію. Після входу під
  власником PR створено.
- Pull request: <https://github.com/mykolaturakki2023-rgb/409CSAD25/pull/1>
  (`feature/lab1-agent` → `develop`, назва `lab1/finish`).
- GitHub Actions, workflow **CI**, подія `pull_request`, коміт `fc24bc0`:
  <https://github.com/mykolaturakki2023-rgb/409CSAD25/actions/runs/47939220663>

| Job | Результат | Artifact |
|-----|-----------|----------|
| `build-and-test (ubuntu-latest)` | ✅ success | `hello-ubuntu-latest` |
| `build-and-test (windows-latest)` | ✅ success | `hello-windows-latest` |
| `build-and-test (macos-latest)` | ✅ success | `hello-macos-latest` |

## Висновки щодо роботи з AI

- AI не вгадував відсутні вхідні дані (номер варіанту), а запитував.
- Кожну зміну перевіряли реальним запуском. Дві з п'яти помилок проявились лише в
  конкретному середовищі (exFAT, `NoDefaultCurrentDirectoryInExePath`), тож без запуску їх
  не було б видно.
- Небезпечні дії (push, PR, видалення, переписування історії) виконувались лише з
  явного підтвердження студента.
