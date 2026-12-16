#!/usr/bin/env bash
# Prose-commitment tests for dev's task-matched routing (change feat-dev-task-routing).
# The thing under test is skill prose, so each check asserts that a concrete textual
# commitment exists, or that a retired contradicting one is gone. Routing judgment
# (which playbook a worded request reaches) is checked by trial, not here: see the
# manual checks in the change's test report. No network; reads files only.
# usage: bash test-task-routing.sh [ROOT]   (needs bash, grep, tr, sed; ROOT defaults to this
# repository and exists so a scratch copy of the prose can be mutated to prove a check is sharp)
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dev="$(cd "$here/.." && pwd)"
repo="$(cd "$dev/../.." && pwd)"
root="${1:-$repo}"
dev="$root/skills/dev"
pass=0 fail=0
check() { if eval "$2"; then pass=$((pass + 1)); echo "ok   $1"; else fail=$((fail + 1)); echo "FAIL $1"; fi; }

# flat FILE: the file as one whitespace-collapsed line, for phrase matching across wraps.
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
# has FILE ERE / lacks FILE ERE: case-insensitive match on the flattened file.
has() { flat "$1" | grep -qiE -- "$2"; }
# lacks needs a non-empty file, so a failed section extraction cannot pass an absence check.
lacks() { [ -s "$1" ] && ! has "$1" "$2"; }
# all_fixed FILE STR...: every literal string appears (case-insensitive) in the flattened file.
all_fixed() { local f="$1" s; shift; for s in "$@"; do flat "$f" | grep -qiF -- "$s" || return 1; done; }

skill="$dev/SKILL.md"
team="$dev/references/playbook-team.md"
gate="$dev/references/team-merge-gate.md"
runstate="$dev/references/team-run-state.md"
review="$dev/references/playbook-review.md"
discovery="$dev/references/playbook-discovery.md"
agents="$root/AGENTS.md"

tmp="$(mktemp -d)" && [ -n "$tmp" ] && [ -d "$tmp" ] || { echo "test-task-routing: mktemp -d failed" >&2; exit 2; }
trap 'rm -rf "$tmp"' EXIT
# range FILE START END OUT: lines from START to just before END (ERE on whole lines).
range() { sed -n "/$2/,/$3/p" "$1" | sed '$d' > "$4"; }
# line FILE ERE OUT: the first line matching, for a one-paragraph extract.
line() { grep -m1 -E -- "$2" "$1" > "$3" || : > "$3"; }

policy="$tmp/policy"; range "$agents" '^## Merge policy' '^## Code Review Rules' "$policy"
grant="$tmp/grant"; flat "$policy" | sed -E 's/\. Every other.*//' > "$grant"
handback="$tmp/handback"; flat "$policy" | sed -E 's/.*Hand the merge back to the user//' > "$handback"
gate2="$tmp/gate2"; range "$gate" '^2\. \*\*Policy and queue' '^3\. \*\*Evidence' "$gate2"
outcomes="$tmp/outcomes"; range "$gate" '^## Outcomes' '^## Merge call' "$outcomes"
step0="$tmp/step0"; range "$team" '^### 0\.' '^### 1\.' "$step0"
step1="$tmp/step1"; range "$team" '^### 1\.' '^### 2\.' "$step1"
freeze="$tmp/freeze"; line "$team" '^3\. \*\*Freeze' "$freeze"
whenteam="$tmp/whenteam"; range "$team" '^## When to Use' '^## What it is' "$whenteam"
logged="$tmp/logged"; line "$runstate" 'The approved queue is logged' "$logged"
route2="$tmp/route2"; range "$skill" '^2\. \*\*Named playbooks' '^3\. \*\*Write-free' "$route2"
explicit="$tmp/explicit"; line "$skill" '^   \*\*Explicit target\.\*\*' "$explicit"
taskm="$tmp/taskm"; line "$skill" '^   \*\*Task-matched playbooks\.\*\*' "$taskm"
declined="$tmp/declined"; line "$skill" '^   \*\*Declined\.\*\*' "$declined"
numbered="$tmp/numbered"; line "$skill" '^   \*\*Numbered `team` invocations\.\*\*' "$numbered"
route35="$tmp/route35"; grep -E '^(3|5)\. ' "$skill" > "$route35"
tail="$tmp/tail"; line "$skill" '^Wording selects' "$tail"

# confirms_first: the task-match confirmation boundary in route 2 (show playbook, target, write scope; write nothing until confirmed).
confirms_first() { has "$taskm" "show the selected playbook, its target and its .{0,3}write scope.{0,3}" && has "$taskm" "write nothing until the user confirms: no change folder, branch, worktree, lock, ledger or reviewer run"; }

# Shared assertions, reused so one wording change is caught under every scenario that depends on it.
# queue_shown: Step 0 shows each change's order, disposition and reason, then waits for an exact go.
queue_shown() { has "$step0" "show the queue \(each change, its order, its disposition and the reason, then the excluded changes\) and wait\. only an explicit, unqualified go on the exact queue shown starts the run"; }
# start_boundary: nothing (no lock, worker or write) exists before the explicit go; the lock is taken only after it.
start_boundary() { has "$step0" "^### 0\. preview and go-ahead read-only, and before the run lock, holds, preflight or any other write: no lock, hold, probe, worktree, brief or file exists from this run until the user answers" && has "$team" "nothing at all until the user.s go-ahead \(step 0 is read-only\)" && has "$step1" "^### 1\. lock and preflight 1\. take the run lock, write the approved queue and the go-ahead message verbatim"; }
# gate_refuses: gate 2 refuses a change whose effective disposition is not merge, reported as refused.
gate_refuses() { has "$gate2" "change must be in that queue with effective disposition .merge.; a change not in the queue \(outside the approved queue, however it became merge-ready\) is refused" && has "$gate2" "a refusal here is .{0,3}refused.{0,3}, with the reason in the report" && has "$outcomes" "not in the approved queue with effective disposition .merge. \(gate 2\) *\| *.{0,3}refused"; }
# ends_merge_ready: the supervisor maps a refusal to the terminal merge-ready outcome.
ends_merge_ready() { has "$team" "\*\*refused\*\* \(a terminal reason: the policy forbids it, the sync limit, a rejected merge call; final as .merge-ready \(<reason>\).\)" && has "$team" "five outcomes: \*\*merged\*\*"; }

# ---- Merge grant: one complete condition in the first sentence, retained gates and paths
check "dev-routing/policy-states-grant#names-go-ahead-and-queue" \
  'has "$grant" "An agent merges a PR only with the user.s go-ahead for that PR: in an active run of .dev.{1,2}s .team. playbook, the run.s queue as the user approved it lists that change for merging, as that run.s supervisor verifies; or the user asks it to merge that PR *$"'
check "dev-routing/policy-states-grant#keyword-no-longer-the-grant" \
  'lacks "$policy" "only under .dev..s .team. playbook \(./dev team.\)"'
check "dev-routing/policy-states-grant#gates-and-reserved-paths-kept" \
  'has "$policy" "squash-merges only when every gate holds on the head commit, re-checked right before merging" && has "$policy" "hand the merge back to the user" && has "$policy" "this merge policy or the code review rules section"'
check "dev-routing/policy-states-grant#every-gate-kept" \
  'all_fixed "$policy" "CI green" "the Codex cross-review converged" "every blocking finding fixed (a reply closes a thread, never a blocker)" "every other CodeRabbit comment fixed or answered" "no unresolved review thread" && has "$policy" "other .dev. playbook stops at merge-ready, or earlier at its own terminal report, and never merges"'
check "dev-routing/policy-states-grant#throttle-rule-kept" \
  'has "$policy" "CodeRabbit review that is rate-limited or paused doesn.t block once every comment it already posted is settled: record the skip and merge without waiting for the cooldown"'
check "dev-routing/policy-states-grant#every-reserved-path-kept" \
  'all_fixed "$handback" "credential handling" "skills/dev/scripts/cross-review.sh" "skills/dev/scripts/test-cross-review.sh" "skills/github/scripts/pr-status.sh" "pr-evidence.py" "wait-for-*.sh" "test-pr-evidence.*" ".github/workflows/" "scripts/check-private.sh" "scripts/install.sh" "REVIEW.md" ".coderabbit.yaml" "this Merge policy or the Code Review Rules section of this file" "the Security and privacy section above"'

# ---- Gate 2 decides from the supervisor's copy, with the decision and its trigger together
check "dev-routing/log-edited#gate-decides-from-supervisor-copy" \
  'has "$gate2" "decides from its own copy only: the queue it showed and the user approved" && has "$gate2" "supervisor.s own copy is the only grant: never the run-state log or directory"'
check "dev-routing/log-edited#gate-log-edit-changes-nothing" \
  'has "$gate2" "logs the queue for reporting only, and an edit to it changes nothing here"'
check "dev-routing/merge-outside-queue#gate-requires-change-in-queue-with-merge" \
  'has "$gate2" "change must be in that queue with effective disposition .merge.; a change not in the queue \(outside the approved queue, however it became merge-ready\) is refused"'
check "dev-routing/merge-outside-queue#outcome-is-refused" \
  'gate_refuses'
check "dev-routing/merge-outside-queue#supervisor-maps-refused-to-merge-ready" \
  'ends_merge_ready'
check "dev-routing/supervisor-lost#gate-refuses-without-copy" \
  'has "$gate2" "a supervisor that no longer holds its copy \(lost context, a different session, a resumed run\) refuses every merge, and each remaining pr stops at .merge-ready."'
check "dev-routing/no-escalation#merge-ready-never-widens" \
  'has "$gate2" "a change approved as .merge-ready. is never merged in this run, even if the policy or its paths later allow it, because merge-ready never widens to merge without a new run and a fresh go-ahead"'
check "dev-routing/narrowed-stays#effective-disposition" \
  'has "$gate2" "effective disposition is the approved one, narrowed by the post-lock freeze or any later fresh check, never widened" && has "$gate2" "a narrowed change stays narrowed at merge time even when its final pr no longer touches the reserved path"'

check "dev-routing/log-edited#fabricated-entry-or-edited-disposition-refused" \
  'gate_refuses && ends_merge_ready && has "$gate2" "a change approved as .merge-ready. is never merged in this run" && has "$gate2" "logs the queue for reporting only, and an edit to it changes nothing here"'
check "dev-routing/no-escalation#gate-refuses-and-ends-merge-ready" \
  'gate_refuses && ends_merge_ready'
check "dev-routing/narrowed-stays#gate-refuses-and-ends-merge-ready" \
  'gate_refuses && ends_merge_ready'

# ---- Team preview, go-ahead and freeze (Step 0, the freeze step, Step 1)
check "dev-routing/team-keyword-queue#unconditional-start-retired" \
  'lacks "$team" "do not ask to confirm a clearly scoped request"'
check "dev-routing/team-keyword-queue#step0-shows-order-disposition-and-waits" \
  'queue_shown && has "$whenteam" "selected by the keyword or by task, started only on a go-ahead"'
check "dev-routing/team-keyword-queue#skill-does-not-exempt-team" \
  'has "$explicit" "keeps its no-confirmation path only when an explicit target follows it: for .spec.,.*for .review.,.*for .discovery." && lacks "$explicit" "for .team." && has "$explicit" "/dev team. always shows its queue and waits for the go-ahead" && has "$tail" "/dev team. always shows its queue and waits for the go-ahead"'
check "dev-routing/preview-no-writes#preview-before-lock-is-read-only" \
  'start_boundary'
check "dev-routing/preview-no-writes#lock-only-after-go" \
  'has "$step1" "^### 1\. lock and preflight 1\. take the run lock, write the approved queue and the go-ahead message verbatim"'
check "dev-routing/preview-no-writes#reads-default-policy-from-host-and-stops" \
  'all_fixed "$step0" "at the repository" "current default tip" "without writing anything locally (no fetch, which writes refs)" "gh api repos/<owner>/<repo>/git/ref/heads/<default> --jq .object.sha" "gh api repos/<owner>/<repo>/contents/AGENTS.md?ref=<sha> --jq .content | base64 -d" && has "$step0" "then the policy at that sha" && has "$step0" "if either read fails, show no queue: report that the policy can.t be verified and stop"'
check "dev-routing/plan-not-go#plan-request-is-not-go" \
  'has "$step0" "a request to show the plan is not a go, and neither is a request to state it .{0,80}: answer it and keep waiting"'
check "dev-routing/conditional-go#conditions-need-fresh-go" \
  'start_boundary && has "$step0" "a go with conditions or changes \(.go, but don.t merge feat-b., .skip feat-c.\) is not a go on that queue: apply the conditions, show the revised queue \(after .don.t merge feat-b., .feat-b. shows as .merge-ready.\) and wait for a fresh go, taking no lock until then"'
check "dev-routing/queue-frozen#set-never-grows" \
  'has "$freeze" "re-resolve the set now that the lock is held. the approved set never grows: a change that appears only now .{0,90} is excluded and reported as not in this run, never started"'
check "dev-routing/queue-frozen#narrow-never-widens" \
  'has "$freeze" "a change that has become ineligible is dropped and reported" && has "$freeze" "a disposition can narrow .{0,80} and the narrowing is logged, but it never widens"'
check "dev-routing/team-by-task#step0-queue-shows-order-disposition-reason" \
  'queue_shown'
check "dev-routing/team-by-task#no-lock-worker-or-write-before-go" \
  'start_boundary && has "$taskm" "write nothing until the user confirms: no change folder, branch, worktree, lock, ledger or reviewer run"'
check "dev-routing/team-by-task#team-header-no-keyword-only" \
  'lacks "$team" "explicit use only\.\*\* the user names it as ./dev team. with"'
check "dev-routing/team-by-task#skill-selects-team-and-requires-go-ahead" \
  'has "$taskm" "one worded as the .team. playbook.s job \(several changes at once, in parallel or as a batch, or merging them\) selects .team." && has "$taskm" "\(for .team., its queue, per step 0 of its reference\), and write nothing until the user confirms: no change folder, branch, worktree, lock, ledger or reviewer run"'

# ---- Queue logged, for reporting only
check "dev-routing/queue-logged#log-has-queue-and-go-message" \
  'has "$logged" "queue/approved., one line per change with its approved disposition" && has "$logged" "queue/go-ahead., holding the user.s go-ahead message verbatim"'
check "dev-routing/queue-logged#written-with-lock-before-workers" \
  'has "$logged" "written with the lock and before any worker starts" && has "$step1" "take the run lock, write the approved queue and the go-ahead message verbatim to the log beside it"'
check "dev-routing/log-edited#log-is-reporting-only" \
  'has "$logged" "for reporting only .{0,60}: no gate, step or worker reads it to decide, or to grant, a merge" && has "$logged" "an edit to these files changes nothing" && has "$step1" "reporting only, never read to decide a merge"'

# ---- SKILL.md routing text (route 2, scoped by paragraph)
check "dev-routing/team-by-task#skill-wording-never-matches-retired" \
  'lacks "$skill" "wording never matches any named playbook" && lacks "$skill" "are selected only by their name"'
check "dev-routing/spec-by-task#skill-confirms-before-writing" \
  'has "$taskm" "asks by task for a spec \(write or specify a change.s spec\)" && has "$taskm" "show the selected playbook, its target and its .{0,3}write scope.{0,3}" && has "$taskm" "write nothing until the user confirms: no change folder, branch, worktree, lock, ledger or reviewer run" && has "$taskm" "selects .spec., .review. or .discovery."'
check "dev-routing/review-by-task#skill-and-playbook-accept-confirmed-task-match" \
  'has "$taskm" "a review \(of a change, a draft, or a pr.s hosted findings; a second opinion; a cross-review\)" && has "$review" "a request .dev. matched to this playbook by task and the user confirmed"'
check "dev-routing/review-by-task#confirmation-boundary-no-reviewer-no-ledger" \
  'confirms_first && has "$taskm" "selects .spec., .review. or .discovery." && has "$review" "asks the user for it, or confirms the one it resolved, and writes nothing until then: it runs no reviewer and creates no ledger, prompt or log file"'
check "dev-routing/discovery-by-task#skill-and-playbook-accept-confirmed-task-match" \
  'has "$taskm" "product discovery \(whether an idea is worth building, viability, job stories\)" && has "$discovery" ".dev. matches a request for product discovery by task and the user confirms it"'
check "dev-routing/discovery-by-task#confirmation-boundary-writes-nothing-first" \
  'confirms_first && has "$taskm" "selects .spec., .review. or .discovery."'
check "dev-routing/contextual-target#skill-contextual-reference-not-explicit" \
  'has "$explicit" "a contextual reference \(.{0,60}\) is never an explicit target, even when you could resolve it, so .{0,4}/dev review this change.{0,4} confirms first"'
check "dev-routing/contextual-target#confirmation-boundary-writes-nothing-first" \
  'confirms_first && has "$review" "or one with only a contextual reference \(.{0,40}\), asks the user for it, or confirms the one it resolved, and writes nothing until then: it runs no reviewer and creates no ledger"'
check "dev-routing/spec-invalid-name#skill-falls-back-to-task-match" \
  'has "$explicit" "for .spec., a kebab-case change name with a .feat-., .fix-. or .chore-. prefix" && has "$explicit" "anything else after a keyword \(.{0,40}\) is not a valid target: never use the words as a change name; handle the request as task-matched, below, proposing a target from the conversation \(for .spec., a .feat-., .fix-. or .chore-. change name\)"'
check "dev-routing/spec-invalid-name#fallback-goes-through-confirmation-first" \
  'confirms_first && has "$explicit" "handle the request as task-matched, below, proposing a target from the conversation" && has "$taskm" "selects .spec., .review. or .discovery."'
check "dev-routing/declined#skill-decline-ends-run" \
  'has "$declined" "a plain decline of the shown playbook or queue .{0,40} ends the run: nothing is written and it starts no other route, since falling through would reach pickup or new work"'
check "dev-routing/declined#team-step0-plain-decline-ends-run" \
  'has "$step0" "a plain decline ends the run \(.dev..s routing\)"'
check "dev-routing/declined-redirect#replacement-request-routed-from-start" \
  'has "$declined" "only a replacement request in the same answer .{0,40} is routed, from the start, as that request, and the declined playbook still writes nothing"'
check "dev-routing/ambiguous-task#skill-asks-which-instead-of-guessing" \
  'has "$taskm" "is ambiguous: ask which one the user means, naming both, and write nothing until they answer"'
check "dev-routing/team-reinvocation#numbered-never-task-matches" \
  'has "$numbered" "numbered .team. re-invocation of a coordinator .{0,10}invocation <i>.{0,3}, invocation 1 included.{0,120}never matches a named or task-matched playbook" && has "$numbered" "it routes to pickup \(route 5\)" && has "$route35" "a numbered .team. re-invocation never matches this route" && has "$route35" "any .team. re-invocation"'
check "dev-routing/team-reinvocation#team-reference-says-invocation-1-is-not-a-start" \
  'has "$whenteam" "a numbered worker invocation .{0,40}invocation 1 included.{0,10} is never a request to start .team.: it routes to pickup"'

# ---- Keyword path and headers
check "dev-routing/keyword-unchanged#playbook-headers-allow-confirmed-task-match" \
  'lacks "$discovery" "selected by that name only" && has "$discovery" "or .dev. matches a request for product discovery by task and the user confirms it" && has "$dev/references/spec-writer.md" "or .dev. matches a request to write the spec by task and the user confirms it" && has "$review" "either .{0,3}/dev review .{1,4}. with an explicit target or a request .dev. matched to this playbook by task and the user confirmed"'
check "dev-routing/keyword-unchanged#explicit-target-keeps-no-confirmation-path" \
  'has "$explicit" "a keyword keeps its no-confirmation path only when an explicit target follows it: for .spec., a kebab-case change name" && has "$explicit" "for .review., a change name, branch name, worktree or file path, or a pr number or url; for .discovery., a description of the idea or project"'
check "dev-routing/keyword-unchanged#spec-with-explicit-target-skips-confirmation" \
  'has "$route2" "/dev spec <feat-name>. → .references/spec-writer.md." && has "$explicit" "a keyword keeps its no-confirmation path only when an explicit target follows it" && has "$tail" "keywords with an explicit target select them without that confirmation"'

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
