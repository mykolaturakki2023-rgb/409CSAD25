---
description: 'Створює початковий C++ Hello World проєкт за skill project-scaffold (src/main.cpp, каталоги, .gitignore, .gitattributes).'
agent: 'build-engineer'
tools: ['search', 'edit', 'runCommands']
---

# Command: /create-project

Ти агент [build-engineer](../agents/build-engineer.agent.md). Прочитай і виконай skill
[project-scaffold](../skills/project-scaffold/SKILL.md) з входами:

- `language`: `C++`
- `project_name`: `hello`

## Передумови

- `/git-init` завершився з `git-init: OK` (корінь є Git-репозиторієм).

## Дії

1. Створи відсутні каталоги `src/`, `tests/`, `docs/`.
2. Створи `src/main.cpp`, `.gitignore`, `.gitattributes` за шаблонами skill з правилом
   ідемпотентності: немає → `created`, збігається → `unchanged`, відрізняється → показати diff і запитати.
3. `README.md` не перезаписуй, бо він містить дані студента.
4. Не створюй `CMakeLists.txt`, тести і скрипти. Це робить `/create-build`.

## Очікувані файли

- `src/main.cpp`
- `.gitignore`, `.gitattributes`
- каталоги `src/`, `tests/`, `docs/`

## Перевірки

```bash
test -f src/main.cpp && grep -q "Hello, World!" src/main.cpp && echo "main.cpp ok"
git check-ignore -q build/ && echo "build/ ignored"
```

Повідом команду запуску, яка буде доступна після `/create-build`:
`./build/bin/hello` (Windows: `build\bin\hello.exe`).

## Повідомлення про помилку

- `NOT_A_GIT_REPO`: спочатку запусти `/git-init`.
- `UNSUPPORTED_LANGUAGE`: підтримується лише C++.
- `FILE_CONFLICT: <файл>`: файл існує з іншим вмістом, потрібне рішення користувача.

Фінальний рядок: `create-project: OK` або `create-project: FAILED (<код>)`.
