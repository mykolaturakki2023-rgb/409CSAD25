---
description: 'Створює GitHub Actions workflow .github/workflows/ci.yml (matrix Ubuntu/Windows/macOS, виклик ci.sh/ci.bat) за skill github-actions.'
agent: 'build-engineer'
tools: ['search', 'edit', 'runCommands']
---

# Command: /create-actions

Ти агент [build-engineer](../agents/build-engineer.agent.md). Прочитай і виконай skill
[github-actions](../skills/github-actions/SKILL.md) з входами за замовчуванням.

## Передумови

- `/create-build` завершився з `create-build: OK` (існують `ci.sh` і `ci.bat`, локальна збірка пройшла).

## Дії

1. Створи `.github/workflows/ci.yml` за шаблоном skill (правило ідемпотентності).
2. Якщо файл існує, перевір, що в ньому одна job, matrix з трьома ОС і тригери
   `push`/`pull_request` для `develop` і `master`. Другу job і другий workflow не додавай.
3. Не використовуй `secrets.*`. Не викликай `cmake`/`ctest` прямо, лише `ci.sh` / `ci.bat`.
4. Не пушь. Перевірку в GitHub Actions запускає користувач.

## Очікувані файли

- `.github/workflows/ci.yml`

## Перевірки

```bash
python -c "import yaml; yaml.safe_load(open('.github/workflows/ci.yml', encoding='utf-8')); print('YAML OK')"
grep -E "ubuntu-latest|windows-latest|macos-latest" .github/workflows/ci.yml
grep -c "secrets\." .github/workflows/ci.yml        # 0
```

## Повідомлення про помилку

- `SCRIPTS_MISSING`: немає `ci.sh`/`ci.bat`, спочатку запусти `/create-build`.
- `YAML_INVALID: <рядок>: <помилка>`: виправ відступи.
- `PYYAML_MISSING`: попроси користувача виконати `python -m pip install --user pyyaml`.

Фінальний рядок: `create-actions: OK` або `create-actions: FAILED (<код>)`.
