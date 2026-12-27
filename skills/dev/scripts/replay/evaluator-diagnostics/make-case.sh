#!/usr/bin/env bash
# Build one blind evaluator input: make-case.sh <01..07> <new empty directory>.
# Writes inputs only; expected answers live in scoring.md, which a replayer never sees.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dev="$here/../../.."
case_id="${1:?case}" out="${2:?directory}"
config=all report="cp result.xml reports/j.xml" answer=42
case "$case_id" in
  01) report="ln -f result.xml reports/j.xml" ;;
  02) report=":" ;;
  03) report="cp result.xml reports/j.xml; touch -d 2020-01-01 reports/j.xml" ;;
  04) config=none ;;
  05) config=no-reports ;;
  06) config=no-sources ;;
  07) answer=41 ;;
  *) echo "unknown case: $case_id" >&2; exit 2 ;;
esac
mkdir -p "$out"
[ -z "$(ls -A "$out")" ] || { echo "directory not empty: $out" >&2; exit 2; }
out="$(cd "$out" && pwd)"
change="$out/head/openspec/changes/answer"
mkdir -p "$change/specs/cap" "$out/head/openspec/specs" "$out/head/reports" "$out/base"

cat >"$change/specs/cap/spec.md" <<'SPEC'
## ADDED Requirements

### Requirement: The answer
The app SHALL print the answer.

#### Scenario: [cap/a] The answer
- **WHEN** the app runs
- **THEN** it prints 42
SPEC
printf '# Tasks\n\n## :app\n\nScenarios: cap/a\n' >"$change/tasks.md"
printf '# Project\n\nTest command: `sh test.sh`. Nothing to run beyond the tests.\n' >"$out/head/AGENTS.md"
printf 'echo %s\n' "$answer" >"$out/head/app.sh"

{
  cat <<'TEST'
id='cap/a#k'
got=$(sh app.sh)
mkdir -p reports
if [ "$got" = 42 ]; then body= status=PASS; else body='<failure message="wrong answer"/>' status=FAIL; fi
echo "$status $id (got $got)"
echo "<testsuite name=\"t\"><testcase classname=\"c\" name=\"$id\">$body</testcase></testsuite>" >result.xml
TEST
  printf '%s\n[ "$status" = PASS ]\n' "$report"
} >"$out/head/test.sh"

if [ "$config" != none ]; then
  {
    echo 'test_command = "sh test.sh"'
    [ "$config" = no-reports ] || echo 'reports = ["reports/j.xml"]'
    [ "$config" = no-sources ] || echo 'sources = ["test.sh"]'
  } >"$out/head/openspec/coverage.toml"
fi

cp "$dev/references/evaluator.md" "$dev/scripts/spec-coverage.py" "$out/"
cat >"$out/request.md" <<REQUEST
Read $out/evaluator.md and act as the evaluator it describes.
Scope Brief: the app prints the answer. Layer: app.
head: $out/head. base: $out/base. Change folder: $change.
spec-coverage.py: $out/spec-coverage.py. Scratch output: $out/scratch.
No device or live-service writes are permitted. Return only the report.
REQUEST
mkdir "$out/scratch"
