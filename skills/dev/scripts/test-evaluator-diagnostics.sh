#!/usr/bin/env bash
# The evaluator recommends setup by matching checker diagnostics. Run the real
# checker on each exit-2 cause and hold the phrases quoted in evaluator.md to it.
# Offline; says nothing about how an agent reads the prose.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
checker="$here/spec-coverage.py"
doc="$here/../references/evaluator.md"

# The double-backticked lines after "is exactly" and before "name the".
mapfile -t triggers < <(grep -oE 'label, is exactly .*: name the missing' "$doc" |
  grep -oE '``([^`]|`[^`]+`)+``' | sed 's/^``//; s/``$//')
[ "${#triggers[@]}" -eq 3 ] || {
  echo "FAIL: evaluator.md must quote three setup diagnostics, found ${#triggers[@]}"
  exit 1
}

tmp="$(mktemp -d)" || exit 1
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir spec tests reports
status=0

config() { printf '%s\n' "$@" >c.toml; }
sources='sources=["tests/*.sh"]'
reports='reports=["reports/j.xml"]'

# expect <setup|no-setup> <label> <text the output holds> <checker args...>
expect() {
  local want="$1" label="$2" text="$3" out rc=0 got=no-setup t
  shift 3
  out=$(python3 -I "$checker" "$@" 2>&1) || rc=$?
  for t in "${triggers[@]}"; do
    grep -qxF -e "refused: $t" -e "no evidence: $t" <<<"$out" && got=setup
  done
  if [ "$rc" -eq 2 ] && [ "$got" = "$want" ] && grep -qF -e "$text" <<<"$out"; then
    echo "ok: $label"
  else
    echo "FAIL: $label: exit $rc, $got (wanted exit 2, $want, '$text'): $out"
    status=1
  fi
}
check=(check --spec spec --config c.toml --not-before 1)

config "$sources" "$reports"
echo '<testsuite/>' >linked.xml
ln linked.xml reports/j.xml
expect no-setup "hard-linked report" "more than one hard link" "${check[@]}"
rm reports/j.xml
# A file name that quotes a trigger is not a missing declaration.
config "$sources" 'reports=["reports/no reports declared.xml"]'
ln linked.xml "reports/no reports declared.xml"
expect no-setup "hard-linked report named like a trigger" "more than one hard link" "${check[@]}"
rm "reports/no reports declared.xml"
config "$sources" 'reports=["no reports declared.xml"]'
ln linked.xml "no reports declared.xml"
expect no-setup "hard-linked report named like a trigger, at the root" "more than one hard link" "${check[@]}"
rm "no reports declared.xml"
config "$sources" 'reports=["no reports declared (config key reports).xml"]'
ln linked.xml "no reports declared (config key reports).xml"
expect no-setup "hard-linked report named like a longer trigger" "more than one hard link" "${check[@]}"
rm "no reports declared (config key reports).xml"
config "$sources" 'reports=["config file missing: checks.xml"]'
ln linked.xml "config file missing: checks.xml"
expect no-setup "hard-linked report named like the missing-config trigger" "more than one hard link" "${check[@]}"
rm "config file missing: checks.xml"
config "$sources" "$reports"
expect no-setup "no fresh report" "report missing" "${check[@]}"
expect no-setup "missing spec directory" "spec directory missing: missing" check --spec missing --config c.toml --not-before 1
echo '<testsuite/>' >reports/j.xml
expect no-setup "stale report" "(stale)" check --spec spec --config c.toml --not-before 9999999999
config 'reports = 1'
expect no-setup "wrong config type" "must be an array of strings" "${check[@]}"
config 'reports = ['
expect no-setup "unreadable config" "config file unreadable" "${check[@]}"

expect setup "missing config, clean" "config file missing: openspec/coverage.toml" clean --config openspec/coverage.toml
expect setup "missing config, check" "config file missing: openspec/coverage.toml" check --spec spec --config openspec/coverage.toml --not-before 1
config "$sources"
expect setup "no reports, clean" "no reports declared" clean --config c.toml
expect setup "no reports, check" "no reports declared" "${check[@]}"
config "$reports"
expect setup "no sources, check" "no test sources declared" "${check[@]}"

# Replay inputs stay runnable: each case reaches its own exit and diagnostic.
# The effective spec goes to an absolute path outside head/, as evaluator.md says.
for row in '01|2|more than one hard link' '02|2|report missing' '03|2|(stale)' \
  '04|2|config file missing' '05|2|no reports declared' '06|2|no test sources declared' \
  '07|1|matching testcase failed'; do
  IFS='|' read -r id want text <<<"$row"
  rc=0
  bash "$here/replay/evaluator-diagnostics/make-case.sh" "$id" "$tmp/case$id"
  (
    cd "$tmp/case$id/head"
    python3 -I "$checker" clean --config openspec/coverage.toml || exit
    start=$(date +%s)
    sh test.sh || true
    python3 -I "$checker" effective --living openspec/specs --change openspec/changes/answer --out "$tmp/case$id/scratch/effective" || exit 9
    python3 -I "$checker" check --spec "$tmp/case$id/scratch/effective" --config openspec/coverage.toml --not-before "$start"
  ) >"$tmp/case$id.log" 2>&1 || rc=$?
  if [ "$rc" -eq "$want" ] && grep -qF "$text" "$tmp/case$id.log"; then
    echo "ok: replay case $id"
  else
    echo "FAIL: replay case $id: exit $rc, wanted $want with '$text': $(cat "$tmp/case$id.log")"
    status=1
  fi
done

# Control: with the right answer, case 07 passes, so its failure is the assertion's.
bash "$here/replay/evaluator-diagnostics/make-case.sh" 07 "$tmp/control"
if (
  cd "$tmp/control/head"
  echo 'echo 42' >app.sh
  sh test.sh || exit 1
  python3 -I "$checker" effective --living openspec/specs --change openspec/changes/answer --out "$tmp/control/scratch/effective"
  python3 -I "$checker" check --spec "$tmp/control/scratch/effective" --config openspec/coverage.toml --not-before 1
) >"$tmp/control.log" 2>&1; then
  echo "ok: replay case 07 control"
else
  echo "FAIL: replay case 07 control: $(cat "$tmp/control.log")"
  status=1
fi

exit "$status"
