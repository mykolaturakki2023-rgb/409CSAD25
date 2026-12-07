---
name: github-actions
description: 'Створює .github/workflows/ci.yml: одна job з matrix ubuntu-latest / windows-latest / macos-latest, яка робить checkout, викликає ci.sh або ci.bat (configure, build, test) і завантажує виконуваний файл hello як artifact. Використовуй після build-and-test.'
---

# Skill: github-actions

## Коли застосовувати

- Команда `/create-actions` (крок 4 оркестратора `/init`).
- Немає `.github/workflows/ci.yml`, або в ньому бракує ОС чи тригерів.
- Передумова: існують `ci.sh` і `ci.bat` (результат `build-and-test`).

## Входи

| Параметр | За замовчуванням | Опис |
|----------|------------------|------|
| `branches` | `develop`, `master`, `main` | гілки для `push` і `pull_request` |
| `os_matrix` | `ubuntu-latest`, `windows-latest`, `macos-latest` | ОС у matrix |
| `unix_script` | `./ci.sh` | скрипт для Linux/macOS |
| `windows_script` | `.\ci.bat` | скрипт для Windows (з явним `.\`) |
| `artifact_path` | `build/bin/hello*` | що завантажити як artifact |

`main` додано, бо гілка за замовчуванням у репозиторії називається `main`.
Методичка вимагає `develop` і `master`, і вони обидва присутні.

## Що створює

`.github/workflows/ci.yml`:

```yaml
name: CI

on:
  push:
    branches: [develop, master, main]
  pull_request:
    branches: [develop, master, main]

permissions:
  contents: read

jobs:
  build-and-test:
    name: build-and-test (${{ matrix.os }})
    runs-on: ${{ matrix.os }}
    strategy:
      fail-fast: false
      matrix:
        os: [ubuntu-latest, windows-latest, macos-latest]

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Configure, build and test (Linux/macOS)
        if: runner.os != 'Windows'
        shell: bash
        run: |
          chmod +x ci.sh
          ./ci.sh

      - name: Configure, build and test (Windows)
        if: runner.os == 'Windows'
        shell: cmd
        run: .\ci.bat

      - name: Upload hello executable
        if: success()
        uses: actions/upload-artifact@v4
        with:
          name: hello-${{ matrix.os }}
          path: build/bin/hello*
          if-no-files-found: error
```

## Правила

1. Workflow **лише викликає скрипти збірки**. Команди `cmake`, `ctest`, `g++` прямо
   в `ci.yml` не пиши: конфігурація, складання і тести виконуються в `ci.sh`/`ci.bat`.
2. Без `secrets.*`, токенів і `env` з ключами. `permissions: contents: read`.
3. Одна job, одна matrix з трьома ОС. `fail-fast: false`, щоб бачити результат кожної ОС.
4. Повторний запуск: якщо `ci.yml` існує і збігається з шаблоном, статус `unchanged`.
   Якщо відрізняється, покажи diff і запитай. Другу job чи другий файл workflow не створюй.

## Перевірка результату

```bash
# YAML is valid
python -c "import yaml,sys; yaml.safe_load(open('.github/workflows/ci.yml', encoding='utf-8')); print('YAML OK')"

# Required content
grep -q "ubuntu-latest"  .github/workflows/ci.yml
grep -q "windows-latest" .github/workflows/ci.yml
grep -q "macos-latest"   .github/workflows/ci.yml
grep -q "pull_request"   .github/workflows/ci.yml
grep -q "develop"        .github/workflows/ci.yml
grep -q "master"         .github/workflows/ci.yml
grep -q "ci.sh"          .github/workflows/ci.yml
grep -q "ci.bat"         .github/workflows/ci.yml
! grep -q "secrets\."    .github/workflows/ci.yml
```

Якщо PyYAML немає, встанови його лише у віртуальне середовище (`python -m venv .venv`)
або попроси користувача. Глобально не встановлюй.

Остаточна перевірка: після push GitHub → Actions → workflow **CI** має три зелені job
`build-and-test (ubuntu-latest|windows-latest|macos-latest)` і artifacts `hello-*`.
Цю перевірку виконує користувач, бо агент сам не пушить.

## Що робити при помилці

| Симптом | Причина | Дія |
|---------|---------|-----|
| `yaml.scanner.ScannerError` | табуляція чи неправильний відступ | Виправ відступи (2 пробіли), повтори перевірку YAML. |
| На Linux job `Permission denied: ./ci.sh` | немає біта виконання | Крок уже робить `chmod +x`. Також `git update-index --chmod=+x ci.sh`. |
| Workflow не запускається | push у гілку поза `branches` | Перевір назву гілки. Для feature-гілки CI стартує при PR у `develop`. |
| `No files were found with the provided path` | `hello` зібрано не в `build/bin` | Перевір `CMAKE_RUNTIME_OUTPUT_DIRECTORY` у `CMakeLists.txt`. |

## Приклад

**Вхід:** `branches=[develop, master, main]`, `os_matrix=[ubuntu-latest, windows-latest, macos-latest]`.

**Очікуваний результат:**

```
github-actions:
  .github/workflows/ci.yml  created
verify: YAML OK
verify: 3 OS in matrix ......... OK
verify: triggers push + PR ..... OK
verify: calls only ci.sh/ci.bat  OK
verify: no secrets ............. OK
```

**Типовий сценарій помилки:** AI вписує в `ci.yml` кроки `cmake -S . -B build` і
`ctest` прямо, оминаючи скрипти. Тоді CI і локальна збірка розходяться, і це порушує
вимогу методички. `/check` ловить це перевіркою «ci.yml не містить `cmake `».
Виправлення: замінити ці кроки викликом `./ci.sh` / `ci.bat`.
