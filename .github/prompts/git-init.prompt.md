---
description: 'Перевіряє Git-репозиторій, створює або оновлює .gitignore і показує стан Git. Нічого не комітить і не пушить.'
agent: 'build-engineer'
tools: ['search', 'edit', 'runCommands']
---

# Command: /git-init

Ти агент [build-engineer](../agents/build-engineer.agent.md). Виконай лише цю команду.

## Передумови

- Встановлено `git` (`git --version` завершується з кодом 0).
- Робочий каталог: корінь проєкту, відкритий у VS Code.

## Дії

1. Виконай `git rev-parse --show-toplevel`.
   - Код 0: репозиторій уже є, нічого не ініціалізуй.
   - Помилка `not a git repository`: виконай `git init -b develop` і повідом `repository: created`.
2. Створи або доповни `.gitignore` за шаблоном із
   [project-scaffold → .gitignore](../skills/project-scaffold/SKILL.md).
   Допиши **лише відсутні рядки**, нічого не видаляй і не переставляй.
3. Створи `.gitattributes` з того ж skill, якщо його немає.
4. Покажи стан Git:
   ```bash
   git branch --show-current
   git branch --list
   git remote -v
   git status --short
   git log --oneline -n 5
   ```
5. Нічого не додавай в індекс, не комітить, не пушить і не перемикай гілки.

## Очікувані файли

| Файл | Статус |
|------|--------|
| `.gitignore` | `created`, `updated (+N lines)` або `unchanged` |
| `.gitattributes` | `created` або `unchanged` |

## Перевірки

```bash
git rev-parse --is-inside-work-tree          # true
git check-ignore -q build/ && echo ok        # ok
grep -cx "build/" .gitignore                 # 1 (рівно один рядок, без дублікатів)
```

## Повідомлення про помилку

- `GIT_NOT_FOUND`: git не встановлено. Встанови Git і повтори `/git-init`.
- `GITIGNORE_WRITE_FAILED: <шлях>: <текст ОС>`: немає прав на запис.
- `BUILD_NOT_IGNORED`: після оновлення `git check-ignore build/` не спрацював.
  Перевір, чи немає в `.gitignore` правила `!build/`.

Фінальний рядок відповіді: `git-init: OK` або `git-init: FAILED (<код>)`.
