#!/usr/bin/env bash
# Prose-commitment tests for dev's task-matched routing (change feat-dev-task-routing).
# The thing under test is skill prose, so each check asserts that a concrete textual
# commitment exists, or that a retired contradicting one is gone. Routing judgment
# (which playbook a worded request reaches) is checked by trial, not here: see the
# manual checks in the change's test report. No network; reads files only.
# usage: bash test-task-routing.sh   (needs bash, grep, tr, sed)
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dev="$(cd "$here/.." && pwd)"
repo="$(cd "$dev/../.." && pwd)"
pass=0 fail=0
check() { if eval "$2"; then pass=$((pass + 1)); echo "ok   $1"; else fail=$((fail + 1)); echo "FAIL $1"; fi; }

# flat FILE: the file as one whitespace-collapsed line, for phrase matching across wraps.
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
# has FILE ERE / lacks FILE ERE: case-insensitive match on the flattened file.
has() { flat "$1" | grep -qiE -- "$2"; }
lacks() { ! has "$1" "$2"; }

skill="$dev/SKILL.md"
team="$dev/references/playbook-team.md"
gate="$dev/references/team-merge-gate.md"
runstate="$dev/references/team-run-state.md"
agents="$repo/AGENTS.md"

# The Merge policy section only, so other sections can't satisfy or poison a check.
policy="$(mktemp)"; trap 'rm -f "$policy"' EXIT
sed -n '/^## Merge policy/,/^## /p' "$agents" | sed '1d;$d' > "$policy"

# Merge grant
check "dev-routing/policy-states-grant#names-go-ahead-and-queue" \
  'has "$policy" "only with the user.s go-ahead" && has "$policy" "approved" && has "$policy" "queue" && has "$policy" "supervisor" && has "$policy" "asks it to merge that PR"'
check "dev-routing/policy-states-grant#keyword-no-longer-the-grant" \
  'lacks "$policy" "only under .dev..s .team. playbook \(./dev team.\)"'
check "dev-routing/policy-states-grant#gates-and-reserved-paths-kept" \
  'has "$policy" "squash-merges only when every gate holds" && has "$policy" "hand the merge back to the user" && has "$policy" "this merge policy or the code review rules section"'

# Gate 2 decides from the supervisor's copy, never the log
check "dev-routing/log-edited#gate-decides-from-supervisor-copy" \
  'has "$gate" "supervisor.s own copy" && has "$gate" "never.{0,60}run.state (log|directory)|not.{0,60}run.state log"'
check "dev-routing/merge-outside-queue#gate-requires-change-in-queue-with-merge" \
  'has "$gate" "queue" && has "$gate" "disposition" && has "$gate" "not in the queue|outside the (approved )?queue|must be in the queue"'
check "dev-routing/supervisor-lost#gate-refuses-without-copy" \
  'has "$gate" "no longer holds"'
check "dev-routing/no-escalation#merge-ready-never-widens" \
  'has "$gate" "merge-ready.{0,200}(new run|fresh go|new go-ahead)"'
check "dev-routing/narrowed-stays#effective-disposition" \
  'has "$gate" "effective disposition"'

# Team preview, go-ahead and freeze
check "dev-routing/team-keyword-queue#unconditional-start-retired" \
  'lacks "$team" "do not ask to confirm a clearly scoped request"'
check "dev-routing/preview-no-writes#preview-before-lock-is-read-only" \
  'has "$team" "read-only" && has "$team" "before the run lock"'
check "dev-routing/plan-not-go#plan-request-is-not-go" \
  'has "$team" "(request|ask) to (show|state) the plan is not a go"'
check "dev-routing/conditional-go#conditions-need-fresh-go" \
  'has "$team" "(conditions|changes).{0,160}(revised queue|fresh go)"'
check "dev-routing/queue-frozen#set-never-grows" \
  'has "$team" "(set|queue) (never|must not|does not) grow|never grows"'
check "dev-routing/team-by-task#team-header-no-keyword-only" \
  'lacks "$team" "explicit use only\.\*\* the user names it as ./dev team. with"'

# Queue logged, for reporting only
check "dev-routing/queue-logged#log-has-queue-and-go-message" \
  'has "$runstate" "approved queue" && has "$runstate" "go-ahead.{0,80}verbatim|verbatim.{0,80}go-ahead"'
check "dev-routing/log-edited#log-is-reporting-only" \
  'has "$runstate" "reporting (only|and audit)|audit only|never.{0,80}(decide|grant)"'

# SKILL.md routing text
check "dev-routing/team-by-task#skill-wording-never-matches-retired" \
  'lacks "$skill" "wording never matches any named playbook" && lacks "$skill" "are selected only by their name"'
check "dev-routing/spec-by-task#skill-confirms-before-writing" \
  'has "$skill" "write scope" && has "$skill" "until the user confirms|before the user confirms|waits? for (the user.s )?confirmation"'
check "dev-routing/contextual-target#skill-contextual-reference-not-explicit" \
  'has "$skill" "contextual" && has "$skill" "never an explicit target|not an explicit target"'
check "dev-routing/spec-invalid-name#skill-falls-back-to-task-match" \
  'has "$skill" "not an explicit target|is not a valid target|invalid (change )?name"'
check "dev-routing/declined#skill-decline-ends-run" \
  'has "$skill" "declin" && has "$skill" "(no|none of the) other route|starts no other route|ends"'
check "dev-routing/ambiguous-task#skill-asks-which-instead-of-guessing" \
  'has "$skill" "asks which one the user means|ask which one the user means|asks which"'

# Playbook headers no longer say keyword-only
check "dev-routing/keyword-unchanged#playbook-headers-allow-confirmed-task-match" \
  'lacks "$dev/references/playbook-discovery.md" "selected by that name only" && has "$dev/references/spec-writer.md" "task|confirm"'

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
