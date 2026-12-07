# Використання

## 1. Передумови

| Інструмент | Мінімальна версія | Перевірка |
|------------|-------------------|-----------|
| Git (з Git Bash на Windows) | 2.x | `git --version` |
| CMake | 3.16 | `cmake --version` |
| Компілятор C++17 | MSVC 2022 / GCC 9 / Clang 10 | `cl`, `g++ --version`, `clang++ --version` |
| Python + PyYAML (для `/check`) | 3.8 | `python -c "import yaml"` |
| VS Code + GitHub Copilot Chat | актуальна | Copilot Chat відповідає без повідомлення про план |

Якщо PyYAML немає: `python -m pip install --user pyyaml`.

Перевірено локально: Windows 11, CMake 4.3.2, Visual Studio 17 2022, Python 3.13, PyYAML 6.0.2.

## 2. Запуск AI-агента (GitHub Copilot у VS Code)

```bash
git clone git@github.com:mykolaturakki2023-rgb/409CSAD25.git
cd 409CSAD25
git switch develop                       # гілка лише з агентом
git switch -c feature/lab1-agent-rerun   # нова гілка для відтворення результату
code .
```

У VS Code:

1. Відкрити **Copilot Chat** (`Ctrl+Alt+I`).
2. У випадному списку агентів (режимів) вибрати **build-engineer**.
   Його опис береться з `.github/agents/build-engineer.agent.md`.
3. Ввести оркестратор:
   ```
   /init
   ```
4. Підтверджувати запуск термінальних команд, які пропонує агент. Очікуваний фінал:
   `CHECK PASSED` і `INIT OK`.

Окремі команди (у тому самому порядку, що й у `/init`):

```
/git-init
/create-project
/create-build
/create-actions
/check
```

Якщо команди `/…` не з'являються, перевір, що в налаштуваннях VS Code увімкнено
`chat.promptFiles: true`, а для skills `chat.useAgentSkills: true`. Назви налаштувань
можуть відрізнятися між версіями VS Code: шукай у Settings за словами `prompt files` і `agent skills`.

## 3. Локальна перевірка без AI

Усі команди виконуються з кореня репозиторію.

### Складання і тести

Linux / macOS / Git Bash на Windows:

```bash
./ci.sh
```

Windows (cmd або PowerShell):

```bat
.\ci.bat
```

Очікуваний кінець виводу:

```
100% tests passed, 0 tests failed out of 2
== Run hello ==
Hello, World!
2 + 3 = 5
CI PASSED
```

### Запуск зібраного проєкту

```bash
./build/bin/hello          # Linux / macOS
build\bin\hello.exe        # Windows
```

### Лише юніт-тест BasicAddition

```bash
ctest --test-dir build -C Release -R BasicAddition --no-tests=error --output-on-failure
ctest --test-dir build -C Release -N        # список тестів: CalcTest.BasicAddition, HelloRuns
```

### Повна перевірка (те саме, що робить `/check`)

```bash
bash .github/scripts/check.sh               # з повним складанням
bash .github/scripts/check.sh --no-build    # лише статичні перевірки
```

Результат: `CHECK PASSED` (код 0) або `CHECK FAILED (N failed)` (код 1).

### Git-гігієна

```bash
git status --short --ignored | grep build   # очікується: !! build/
git ls-files build                          # очікується: порожньо
```

## 4. Демонстрація реакції `/check` на поломку

```bash
# 1. Зламати функцію add (у src/calc.cpp замінити "a + b" на "a - b")
sed -i 's/return a + b;/return a - b;/' src/calc.cpp
bash .github/scripts/check.sh               # CHECK FAILED (2 failed): CalcTest.BasicAddition (Failed)

# 2. Відновити
git checkout -- src/calc.cpp                # або повернути "a + b" вручну
bash .github/scripts/check.sh               # CHECK PASSED
```

## 5. GitHub Actions

Workflow `.github/workflows/ci.yml` запускається при `push` і `pull_request` у `develop`,
`master`, `main`. Для гілки `feature/...` він стартує під час створення PR у `develop`.

Результат: GitHub → **Actions** → **CI** → три job
`build-and-test (ubuntu-latest | windows-latest | macos-latest)`, а на сторінці запуску
artifacts `hello-<os>` з виконуваним файлом.

Локальна перевірка YAML:

```bash
python -c "import yaml; yaml.safe_load(open('.github/workflows/ci.yml', encoding='utf-8')); print('YAML OK')"
```
