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
# The new time has to be handed to (e) in the same clause; a bare "new time" doesn't say the check uses it.
used_time='((new|fresh|later|second) (time|timestamp)[^.;]{0,30}(\(e\)|--not-before)[^.;]{0,20}(us|pass|take)|(\(e\)|--not-before)[^.;]{0,30}(that|new|fresh|later|second) (time|timestamp|one))'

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
# post_check LINE OUT: from the first post-staging status command that follows `git add -- openspec/specs`
# up to the validate command. Empty when there is no such command after staging.
status_cmd='git status --porcelain --ignored --untracked-files=all -- openspec/specs'
post_check() {
  local s="$1"
  case "$s" in *'git add -- openspec/specs'*) s="${s#*git add -- openspec/specs}" ;; *) s="" ;; esac
  case "$s" in *"$status_cmd"*) s="${s#*"$status_cmd"}" ;; *) s="" ;; esac
  s="${s%%openspec validate --specs*}"
  printf '%s' "${s:+$status_cmd$s}" > "$2"
}
# pre_check LINE OUT: the text before the merge command, where the clean-tree check lives.
pre_check() {
  local s="$1"
  case "$s" in *'spec-coverage.py merge'*) s="${s%%spec-coverage.py merge*}" ;; *) s="" ;; esac
  printf '%s' "$s" > "$2"
}
writer_line="$(sed -n '/^## Archive action/,/^## Artifact templates/p' "$refs/spec-writer.md" | grep -m1 '^1\. ')"
life_line="$(grep -m1 '^4\. \*\*Archive move' "$refs/lifecycle.md")"
writer="$tmp/writer"; post_check "$writer_line" "$writer"
life="$tmp/life"; post_check "$life_line" "$life"
writer_pre="$tmp/writer-pre"; pre_check "$writer_line" "$writer_pre"
life_pre="$tmp/life-pre"; pre_check "$life_line" "$life_pre"

# One pattern per outcome of a stop, so dropping any one clause fails its own check.
detects() { has "$1" '!!' && has "$1" '\?\?' && has "$1" '(^|[^a-z])stop'; }
restores='git restore --source=HEAD --staged --worktree -- openspec/specs'
removes='(remove|delete)s? (the |those |these )?(paths?|files?)[^.;(]{0,30}!![^.;(]{0,20}\?\?'
keeps_folder="((do not|don't|never|without) mov(e|ing) the (change )?folder|change folder (is|stays) (not moved|in place))"
# A report verb: "remove the paths" in the cleanup instruction must not count as naming them.
names='(^|[^a-z])(name|names|naming|report|reports|reporting) (the |those |these |each )?paths'
# proceeds FILE: staged entries alone go on. Staged lines print after `git add`, so "prints nothing" is wrong here.
proceeds() {
  has "$1" '(staged entries only|only staged entries),? (the archive )?(go(es)? on|proceeds?|continues?)' &&
    has "$1" 'any .?!!.? or .?\?\?.? line' && lacks "$1" 'prints? nothing'
}
cleans_first() { has "$1" "$status_cmd.? (must )?prints? nothing"; }

check "spec-coverage/ignored-new-capability-stops#writer-detects an ignored or untracked line stops" 'detects "$writer"'
check "spec-coverage/ignored-new-capability-stops#writer-restores the stop restores the living spec" 'has "$writer" "$restores"'
check "spec-coverage/ignored-new-capability-stops#writer-removes the stop removes the !! and ?? paths" 'has "$writer" "$removes"'
check "spec-coverage/ignored-new-capability-stops#writer-folder the change folder is not moved" 'has "$writer" "$keeps_folder"'
check "spec-coverage/ignored-new-capability-stops#writer-names the stop names the paths" 'has "$writer" "$names"'
check "spec-coverage/ignored-new-capability-stops#life-detects the mirrored step stops on the same lines" 'detects "$life"'
check "spec-coverage/ignored-new-capability-stops#life-restores the mirrored step restores" 'has "$life" "$restores"'
check "spec-coverage/ignored-new-capability-stops#life-removes the mirrored step removes the paths" 'has "$life" "$removes"'
check "spec-coverage/ignored-new-capability-stops#life-folder the mirrored step does not move the folder" 'has "$life" "$keeps_folder"'
check "spec-coverage/ignored-new-capability-stops#life-names the mirrored step names the paths" 'has "$life" "$names"'
check "spec-coverage/ignored-new-capability-stops#writer-clean-tree the check before merge lists every untracked file" 'cleans_first "$writer_pre"'
check "spec-coverage/ignored-new-capability-stops#life-clean-tree the mirrored check before merge does too" 'cleans_first "$life_pre"'
check "spec-coverage/tracked-archive-unchanged#spec-writer staged entries go on, only !! or ?? stop" 'proceeds "$writer"'
check "spec-coverage/tracked-archive-unchanged#lifecycle the mirrored Phase 4 step 4 does the same" 'proceeds "$life"'

# Replay in a scratch repository with an ignore rule over some capability names.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
change=openspec/changes/feat-x
g() { git -C "${repo:?}" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }
status() { g status --porcelain --ignored --untracked-files=all -- openspec/specs; }
delta() { # delta CAPABILITY REQUIREMENT
  mkdir -p "$repo/$change/specs/$1" &&
    printf '## ADDED Requirements\n\n### Requirement: %s\nThe system SHALL work.\n\n#### Scenario: [%s/%s] S\n- **WHEN** x\n- **THEN** y\n' \
      "$2" "$1" "$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')" > "$repo/$change/specs/$1/spec.md"
}
living_files() { (cd "${repo:?}" && { [ ! -d openspec/specs ] || find openspec/specs -type f -exec cksum {} + | sort -k3; }); }
# stage_merge NAME KIND SHOW: guard, merge the deltas, stage. KIND: living (one living spec), mixed (also a
# second new capability and a change to the living spec), first (no living spec). SHOW=no hides untracked files.
stage_merge() {
  repo="$(mktemp -d "$tmp/arch.XXXXXX")" || return 1
  mkdir -p "$repo/openspec" && g init -q || return 1
  [ "$3" != no ] || g config status.showUntrackedFiles no || return 1
  printf 'openspec/specs/cache-*/\n' > "$repo/.gitignore"
  if [ "$2" != first ]; then
    mkdir -p "$repo/openspec/specs/base" &&
      printf '# base Specification\n\n## Purpose\nP.\n\n## Requirements\n\n### Requirement: Old\nThe system SHALL work.\n\n#### Scenario: [base/old] S\n- **WHEN** x\n- **THEN** y\n' > "$repo/openspec/specs/base/spec.md" || return 1
  fi
  delta "$1" R || return 1
  if [ "$2" = mixed ]; then delta other R && delta base New || return 1; fi
  g add -A && g commit -qm base && [ -z "$(status)" ] || return 1
  before="$(living_files)"
  (cd "$repo" && python3 -I "$script" merge --living openspec/specs --change "$change" >/dev/null) || return 1
  [ -f "$repo/openspec/specs/$1/spec.md" ] || return 1
  # With only ignored output there is nothing to add under openspec/specs on a first archive.
  g add -- openspec/specs >/dev/null 2>&1 || [ "$2" = first ]
}
# stops_clean KIND: for both settings, the status shows the ignored file, and the prescribed restore and
# removal put openspec/specs back, leave nothing staged and leave the change folder where it was.
stops_clean() {
  local show out err p
  for show in all no; do
    stage_merge cache-x "$1" "$show" || return 1
    out="$(status)"
    printf '%s\n' "$out" | grep -qx '!! openspec/specs/cache-x/spec.md' || return 1
    if [ "$1" = mixed ]; then
      printf '%s\n' "$out" | grep -q '^A  openspec/specs/other/spec.md' &&
        printf '%s\n' "$out" | grep -q '^M  openspec/specs/base/spec.md' || return 1
    fi
    err="$(g restore --source=HEAD --staged --worktree -- openspec/specs 2>&1)" ||
      { [ "$1" = first ] && printf '%s' "$err" | grep -q 'did not match any file'; } || return 1
    while IFS= read -r p; do rm -f -- "${repo:?}/${p:?}" || return 1; done < <(printf '%s\n' "$out" | sed -nE 's/^(!!|\?\?) //p')
    [ "$(living_files)" = "$before" ] && [ -z "$(status)" ] && g diff --cached --quiet &&
      [ -f "$repo/$change/specs/cache-x/spec.md" ] && [ ! -e "$repo/openspec/changes/archive" ] || return 1
  done
}
# The reason for --untracked-files=all: the short form says nothing about the same ignored file.
short_form_blind() {
  stage_merge cache-x living no && [ -z "$(g status --porcelain --ignored -- openspec/specs)" ] && [ -n "$(status)" ]
}
# A normal archive: only staged entries, then the move; one commit holds the living spec and the folder.
normal_archive() {
  local show out files
  for show in all no; do
    stage_merge plain living "$show" || return 1
    out="$(status)"
    printf '%s\n' "$out" | grep -q '^A  openspec/specs/plain/spec.md' && ! printf '%s\n' "$out" | grep -qE '^(!!|\?\?)' || return 1
    mkdir -p "$repo/openspec/changes/archive" && g mv "$change" openspec/changes/archive/feat-x && g commit -qm archive || return 1
    files="$(g show --name-only --no-renames --format= HEAD)"
    printf '%s\n' "$files" | grep -qx 'openspec/specs/plain/spec.md' &&
      printf '%s\n' "$files" | grep -qx 'openspec/changes/archive/feat-x/specs/plain/spec.md' &&
      printf '%s\n' "$files" | grep -qx "$change/specs/plain/spec.md" && [ -z "$(g status --porcelain --untracked-files=all)" ] || return 1
  done
}
check "spec-coverage/ignored-new-capability-stops#replay restore and removal undo the merge, with untracked files shown or hidden" 'stops_clean living'
check "spec-coverage/ignored-new-capability-stops#replay-mixed also with a staged new capability and a modified living spec" 'stops_clean mixed'
check "spec-coverage/ignored-new-capability-stops#replay-first also on a first archive, where git restore has nothing to restore" 'stops_clean first'
check "spec-coverage/ignored-new-capability-stops#replay-hidden without --untracked-files=all the file stays unseen" 'short_form_blind'
check "spec-coverage/tracked-archive-unchanged#replay the living spec and the moved folder land in one commit" 'normal_archive'

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
