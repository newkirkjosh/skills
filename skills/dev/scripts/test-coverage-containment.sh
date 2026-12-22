#!/usr/bin/env bash
# Tests for the two prose fixes of change fix-spec-coverage-containment: the evaluator's retry after a
# cached run, and the archive action's post-staging check. Each has scoped checks on the prose (red until
# the prose commits to the behaviour) and a scratch replay of the mechanism with the real script and git
# (documents why the prose is needed; passes with or without it). No network.
# usage: bash test-coverage-containment.sh [ROOT]   (needs bash, git, grep, sed, python3 >= 3.11; ROOT
# defaults to this repository and exists so a mutated copy of the prose can prove a check is sharp)
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/spec-coverage.py"
root="${1:-$(cd "$here/../../.." && pwd)}"
refs="$root/skills/dev/references"
pass=0 fail=0
check() { if eval "$2"; then pass=$((pass + 1)); echo "ok   $1"; else fail=$((fail + 1)); echo "FAIL $1"; fi; }

tmp="$(mktemp -d)" && [ -n "$tmp" ] && [ -d "$tmp" ] || { echo "test-coverage-containment: mktemp -d failed" >&2; exit 2; }
trap 'rm -rf "$tmp"' EXIT
# has/lacks FILE ERE: case-insensitive; both fail on an empty extract, so a lost section can't pass.
has() { [ -s "$1" ] && grep -qiE -- "$2" "$1"; }
lacks() { [ -s "$1" ] && ! grep -qiE -- "$2" "$1"; }

# ---- evaluator.md step 5(c): the retry after a cached run
stepc="$tmp/stepc"
grep -m1 '^5\. \*\*Prove scenario coverage' "$refs/evaluator.md" | sed -n 's/.*; (c) /(c) /p' | sed 's/ (d) `python3.*//' > "$stepc"
again_clean='(\(a\)|`?clean`?)'
new_time="(\\(b\\)|(new|fresh|second|later)[^.;]{0,30}(time|timestamp)|(time|timestamp)[^.;]{0,30}(again|anew)|date \\+%s)"
used_time='(\(e\)|--not-before|(new|fresh|second|later|that)[^.;]{0,20}(time|timestamp))'

check "spec-coverage/retry-restarts-clean#clean-again step 5(c) sends a retry back through clean" \
  'has "$stepc" "(retry|retries|rerun|forced)" && has "$stepc" "$again_clean"'
check "spec-coverage/retry-restarts-clean#new-time step 5(c) has the retry record a new time" \
  'has "$stepc" "$new_time"'
check "spec-coverage/retry-restarts-clean#check-uses-it step 5(c) has the coverage check use the new time" \
  'has "$stepc" "$used_time"'
check "spec-coverage/retry-restarts-clean#every-retry step 5(c) applies this to every retry, not only one kind" \
  'has "$stepc" "(every|each|any) [^.;]{0,30}(retry|rerun|run)"'
check "spec-coverage/restored-report-not-credited#prose step 5(c) deletes reports before the forced run" \
  'has "$stepc" "(retry|retries|rerun)[^.]{0,160}$again_clean|$again_clean[^.]{0,160}before[^.]{0,60}(retry|rerun|forced)"'

# Replay: a cached run restores a passing report with a fresh mtime and the forced run never rewrites it.
r="$tmp/retry"; mkdir -p "$r/spec/cap" "$r/tests" "$r/reports"
printf '# cap Specification\n\n## Purpose\nP.\n\n## Requirements\n\n### Requirement: R\nThe system SHALL work.\n\n#### Scenario: [cap/one] One\n- **WHEN** x\n- **THEN** y\n' > "$r/spec/cap/spec.md"
printf 'test("cap/one#k works")\n' > "$r/tests/a.txt"
restore_report() { printf '<testsuite><testcase classname="c" name="cap/one#k works"/></testsuite>\n' > "$r/reports/j.xml"; }
sc() { (cd "$r" && python3 -I "$script" "$@" 2>&1); }
ck() { sc check --spec spec --sources 'tests/*.txt' --reports reports/j.xml --not-before "$1"; }
replay_restored() {
  local t1 out rc
  sc clean --reports reports/j.xml >/dev/null || return 1
  t1=$(date +%s); restore_report                    # the cached run
  ck "$t1" >/dev/null || return 1                   # without a restart the restored file is credited
  sc clean --reports reports/j.xml >/dev/null || return 1
  t1=$(date +%s)                                    # the forced run writes nothing for this class
  out=$(ck "$t1"); rc=$?
  [ "$rc" -ne 0 ] && [ ! -e "$r/reports/j.xml" ] && printf '%s\n' "$out" | grep -q 'report missing'
}
check "spec-coverage/restored-report-not-credited#replay after clean and a new time the restored report is gone" 'replay_restored'

# ---- Archive action: the post-staging check, in spec-writer.md and its mirror in lifecycle.md
# post_check LINE OUT: from the first `git status ... --ignored` that follows `git add -- openspec/specs`
# up to the validate command. Empty when there is no such command after staging.
post_check() {
  local s="$1"
  case "$s" in *'git add -- openspec/specs'*) s="${s#*git add -- openspec/specs}" ;; *) s="" ;; esac
  case "$s" in *'git status --porcelain --ignored -- openspec/specs'*) s="${s#*git status --porcelain --ignored -- openspec/specs}" ;; *) s="" ;; esac
  s="${s%%openspec validate --specs*}"
  printf '%s' "${s:+git status --porcelain --ignored -- openspec/specs$s}" > "$2"
}
writer="$tmp/writer"; post_check "$(sed -n '/^## Archive action/,/^## Artifact templates/p' "$refs/spec-writer.md" | grep -m1 '^1\. ')" "$writer"
life="$tmp/life"; post_check "$(grep -m1 '^4\. \*\*Archive move' "$refs/lifecycle.md")" "$life"

# stops FILE: an ignored or untracked line stops, restores, removes those paths and names them.
stops() {
  has "$1" '!!' && has "$1" '\?\?' && has "$1" 'stop' && has "$1" 'restor' &&
    has "$1" '(remov|delet)[^.]{0,100}(untracked|ignored|listed|those|them|named)' &&
    has "$1" '(nam(e|es|ing)|report|list)[^.]{0,40}(path|them)'
}
# proceeds FILE: only !! and ?? lines stop. Staged lines print after `git add`, so "prints nothing" is wrong here.
proceeds() { has "$1" '!!' && has "$1" '\?\?' && lacks "$1" 'prints? nothing'; }

check "spec-coverage/ignored-new-capability-stops#spec-writer an ignored path after staging restores and stops" 'stops "$writer"'
check "spec-coverage/ignored-new-capability-stops#lifecycle the mirrored Phase 4 step 4 does the same" 'stops "$life"'
check "spec-coverage/tracked-archive-unchanged#spec-writer only ignored or untracked lines stop the archive" 'proceeds "$writer"'
check "spec-coverage/tracked-archive-unchanged#lifecycle the mirrored Phase 4 step 4 does the same" 'proceeds "$life"'

# Replay in a scratch repository with an ignore rule over some capability names.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
# archive_replay NAME: guard, merge a new capability NAME, stage; leaves the post-staging status in $status.
status=""
archive_replay() {
  local a="$tmp/arch-$1"
  mkdir -p "$a/openspec/specs/base" "$a/change/specs/$1" || return 1
  printf 'openspec/specs/cache-*/\n' > "$a/.gitignore"
  printf '# base Specification\n' > "$a/openspec/specs/base/spec.md"
  printf '## ADDED Requirements\n\n### Requirement: R\nThe system SHALL work.\n\n#### Scenario: [%s/one] One\n- **WHEN** x\n- **THEN** y\n' "$1" > "$a/change/specs/$1/spec.md"
  git -C "$a" init -q && git -C "$a" add -A &&
    git -C "$a" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -qm base || return 1
  [ -z "$(git -C "$a" status --porcelain --ignored -- openspec/specs)" ] || return 1
  (cd "$a" && python3 -I "$script" merge --living openspec/specs --change change >/dev/null) || return 1
  [ -f "$a/openspec/specs/$1/spec.md" ] && git -C "$a" add -- openspec/specs || return 1
  status="$(git -C "$a" status --porcelain --ignored -- openspec/specs)"
}
check "spec-coverage/ignored-new-capability-stops#replay staging skips it and the status shows !!" \
  'archive_replay cache-x && printf "%s\n" "$status" | grep -q "^!! openspec/specs/cache-x/"'
check "spec-coverage/tracked-archive-unchanged#replay a staged capability shows no !! or ?? line" \
  'archive_replay plain && printf "%s\n" "$status" | grep -q "^A  openspec/specs/plain/spec.md" && ! printf "%s\n" "$status" | grep -qE "^(!!|\?\?)"'

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
