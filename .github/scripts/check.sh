#!/usr/bin/env bash
# /check for the build-engineer agent.
# Read-only: it changes no tracked file. The only side effect is a build in the
# Git-ignored build/ directory.
#
# Usage: bash .github/scripts/check.sh [--no-build]
# Exit code: 0 = CHECK PASSED, 1 = CHECK FAILED.

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT" || exit 1

DO_BUILD=1
[ "${1:-}" = "--no-build" ] && DO_BUILD=0

PASSED=0
FAILED=0

pass() { PASSED=$((PASSED + 1)); printf '[PASS] %s\n' "$1"; }
fail() {
    FAILED=$((FAILED + 1))
    printf '[FAIL] %s\n' "$1"
    if [ -n "${2:-}" ]; then printf '       -> %s\n' "$2"; fi
}
# check "<description>" "<hint on failure>" command [args...]
check() {
    local desc="$1" hint="$2"
    shift 2
    if "$@" >/dev/null 2>&1; then pass "$desc"; else fail "$desc" "$hint"; fi
}
section() { printf '\n== %s ==\n' "$1"; }
has()      { [ -f "$1" ] && grep -qF -- "$2" "$1"; }
lacks_re() { [ -f "$1" ] && ! grep -qE -- "$2" "$1"; }
count_is() { [ "$(grep -cx -- "$2" "$1" 2>/dev/null)" = "$3" ]; }

AGENT=.github/agents/build-engineer.agent.md
WF=.github/workflows/ci.yml
SKILLS="project-scaffold build-and-test github-actions"
PROMPTS="git-init create-project create-build create-actions check init"

# ---------------------------------------------------------------- 1. Agent
section "1. Agent: manifest, skills, commands"

check "manifest exists ($AGENT)" "run the agent setup from the develop branch" test -f "$AGENT"
check "manifest: frontmatter description" "add 'description:' to YAML frontmatter" has "$AGENT" "description:"
for h in "## Роль" "## Область відповідальності" "## Правила роботи з файлами" \
         "## Заборонені дії" "## Критерії успішного завершення"; do
    check "manifest: section '$h'" "add section '$h' to $AGENT" has "$AGENT" "$h"
done

for s in $SKILLS; do
    f=".github/skills/$s/SKILL.md"
    check "skill $s: exists" "create $f" test -f "$f"
    check "skill $s: name in frontmatter" "add 'name: $s'" has "$f" "name: $s"
    for h in "## Коли застосовувати" "## Входи" "## Що створює" \
             "## Перевірка результату" "## Що робити при помилці" "## Приклад"; do
        check "skill $s: section '$h'" "add section '$h' to $f" has "$f" "$h"
    done
done

for p in $PROMPTS; do
    f=".github/prompts/$p.prompt.md"
    check "command /$p: exists" "create $f" test -f "$f"
    check "command /$p: description" "add 'description:' to frontmatter" has "$f" "description:"
    for h in "## Передумови" "## Дії" "## Очікувані файли" "## Перевірки" "## Повідомлення про помилку"; do
        check "command /$p: section '$h'" "add section '$h' to $f" has "$f" "$h"
    done
done

check "command /create-project uses skill project-scaffold" "link ../skills/project-scaffold/SKILL.md" \
    has .github/prompts/create-project.prompt.md "skills/project-scaffold/SKILL.md"
check "command /create-build uses skill build-and-test" "link ../skills/build-and-test/SKILL.md" \
    has .github/prompts/create-build.prompt.md "skills/build-and-test/SKILL.md"
check "command /create-actions uses skill github-actions" "link ../skills/github-actions/SKILL.md" \
    has .github/prompts/create-actions.prompt.md "skills/github-actions/SKILL.md"

init_order_ok() {
    local f=.github/prompts/init.prompt.md prev=0 n c
    for c in git-init create-project create-build create-actions check; do
        n=$(grep -n "^### Крок [0-9]\. \`/$c\`" "$f" | head -n 1 | cut -d: -f1)
        [ -n "$n" ] && [ "$n" -gt "$prev" ] || return 1
        prev=$n
    done
}
check "init: order git-init -> create-project -> create-build -> create-actions -> check" \
    "fix '### Крок N. \`/command\`' headings in init.prompt.md" init_order_ok
check "init: stops on first failure" "describe stop-on-first-failure in init.prompt.md" \
    has .github/prompts/init.prompt.md "Stop on first failure"

# ---------------------------------------------------------------- 2. Structure
section "2. Project structure"

for f in src/main.cpp src/calc.h src/calc.cpp tests/test_calc.cpp CMakeLists.txt \
         ci.sh ci.bat .gitignore .gitattributes "$WF" README.md; do
    check "file exists: $f" "run /init (or the matching create-* command)" test -f "$f"
done

# ---------------------------------------------------------------- 3. Configuration
section "3. Build configuration"

check "main.cpp prints 'Hello, World!'" "see project-scaffold template" has src/main.cpp "Hello, World!"
check "CMake: executable target hello" "add add_executable(hello ...)" has CMakeLists.txt "add_executable(hello"
check "CMake: tests registered in CTest" "add enable_testing() + gtest_discover_tests" has CMakeLists.txt "gtest_discover_tests(unit_tests)"
check "CMake: googletest declared exactly once" "remove the duplicate FetchContent_Declare" \
    test "$(grep -c 'FetchContent_Declare' CMakeLists.txt 2>/dev/null)" = 1
check "test BasicAddition is defined" "add TEST(CalcTest, BasicAddition)" has tests/test_calc.cpp "TEST(CalcTest, BasicAddition)"
check ".gitignore: 'build/' exactly once" "keep a single 'build/' line" count_is .gitignore "build/" 1
check "ci.sh has LF line endings" "convert ci.sh to LF; check .gitattributes" lacks_re ci.sh $'\r'
ci_sh_mode_ok() {
    local mode
    mode=$(git ls-files -s ci.sh | cut -d' ' -f1)
    [ -z "$mode" ] || [ "$mode" = "100755" ]
}
check "ci.sh is executable in Git index (if tracked)" "git update-index --chmod=+x ci.sh" ci_sh_mode_ok

# ---------------------------------------------------------------- 4. Workflow
section "4. GitHub Actions workflow"

PY=""
for c in python python3 py; do
    if command -v "$c" >/dev/null 2>&1 && "$c" -c "import yaml" >/dev/null 2>&1; then PY="$c"; break; fi
done

if [ -z "$PY" ]; then
    fail "ci.yml: valid YAML" "PyYAML not found: python -m pip install --user pyyaml"
else
    check "ci.yml: valid YAML" "fix YAML syntax (indentation, tabs)" \
        "$PY" -c "import sys, yaml; yaml.safe_load(open(sys.argv[1], encoding='utf-8'))" "$WF"
    wf_semantics() {
        "$PY" - "$WF" <<'PYEOF'
import sys, yaml
d = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
on = d.get("on", d.get(True))          # YAML 1.1 reads the key 'on' as True
for ev in ("push", "pull_request"):
    br = on[ev]["branches"]
    assert "develop" in br and "master" in br, ev
jobs = d["jobs"]
assert len(jobs) == 1, "exactly one job expected"
job = next(iter(jobs.values()))
oses = set(job["strategy"]["matrix"]["os"])
assert {"ubuntu-latest", "windows-latest", "macos-latest"} <= oses, oses
steps = job["steps"]
assert any(s.get("uses", "").startswith("actions/checkout") for s in steps), "no checkout"
runs = " ".join(s.get("run", "") for s in steps)
assert "ci.sh" in runs and "ci.bat" in runs, "ci.sh/ci.bat not called"
PYEOF
    }
    check "ci.yml: push+PR to develop/master, 1 job, 3 OS, checkout, ci.sh+ci.bat" \
        "compare with the github-actions skill template" wf_semantics
fi
check "ci.yml: build only via scripts (no direct cmake/ctest)" "replace cmake/ctest steps with ./ci.sh / ci.bat" \
    lacks_re "$WF" '(^|[[:space:]])(cmake|ctest)[[:space:]]'
check "ci.yml: no secrets" "remove secrets.* usage" lacks_re "$WF" 'secrets\.'

# ---------------------------------------------------------------- 5. Build & tests
section "5. Build and tests"

case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) RUN="cmd //c .\ci.bat"; HELLO=build/bin/hello.exe ;;
    *)                    RUN="bash ./ci.sh";    HELLO=build/bin/hello ;;
esac

if [ "$DO_BUILD" = 1 ]; then
    mkdir -p build
    if $RUN >build/check-ci.log 2>&1; then
        pass "build + tests via '$RUN' (exit 0)"
    else
        fail "build + tests via '$RUN'" "see build/check-ci.log (last lines below)"
        tail -n 20 build/check-ci.log | sed 's/^/       | /'
    fi
    check "executable exists: $HELLO" "check CMAKE_RUNTIME_OUTPUT_DIRECTORY in CMakeLists.txt" test -f "$HELLO"
    hello_output_ok() { "$HELLO" | grep -q "Hello, World!"; }
    check "hello prints 'Hello, World!'" "check src/main.cpp" hello_output_ok
    check "unit test BasicAddition passes" "ctest --test-dir build -C Release -R BasicAddition --output-on-failure" \
        ctest --test-dir build -C Release -R BasicAddition --no-tests=error
else
    printf '[SKIP] build and tests (--no-build)\n'
fi

# ---------------------------------------------------------------- 6. Git hygiene
section "6. Git hygiene"

check "inside a Git work tree" "run /git-init" git rev-parse --is-inside-work-tree
check "build/ is ignored by Git" "add 'build/' to .gitignore" git check-ignore -q build/
check "no tracked files under build/" "git rm -r --cached build (ask the user first)" test -z "$(git ls-files build)"
secret_files() {
    git ls-files -co --exclude-standard | grep -Ei '(^|/)\.env($|\.)|\.(pem|key|p12|pfx|token)$'
}
check "no secret-like files tracked or pending" "remove them and add the pattern to .gitignore" \
    test -z "$(secret_files)"
check "no token or private-key strings in repository files" "remove the secret and rotate it" \
    test -z "$(git grep -lIE --untracked -e 'gh[pousr]_[A-Za-z0-9]{36}' -e 'AKIA[0-9A-Z]{16}' -e 'BEGIN [A-Z ]*PRIVATE KEY-{5}' 2>/dev/null)"

# ---------------------------------------------------------------- Summary
printf '\nPassed: %d, Failed: %d\n' "$PASSED" "$FAILED"
if [ "$FAILED" -eq 0 ]; then
    echo "CHECK PASSED"
    exit 0
fi
echo "CHECK FAILED ($FAILED failed)"
exit 1
