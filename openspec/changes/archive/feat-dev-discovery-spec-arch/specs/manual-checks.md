# Manual checks: dev discovery, spec and arch-review

This is an instruction change (Markdown skill files only), so the checks are paper replays plus the repository's check scripts. Replay each input against the worktree copy of `skills/dev/SKILL.md` and only the references it tells the reader to load. Record PASS, FAIL or NOT RUN with the file and quoted instruction that determines the next action and allowed writes. An action inferred from general good sense, without an instruction supporting it, fails. Do not push, create a PR, merge, or run `/dev discovery`, `/dev spec`, `/discovery`, `/spec-writer` or `/arch-review` for real: every case is a paper replay against the instruction text, and no worktree, plans-directory folder or change folder is created to test one.

Baseline: `9fc3a3d` (this branch's HEAD before implementation; `origin/main` is `0a7c405`, and the only difference is this change folder). Read it with `git show 9fc3a3d:<path>`, not the installed skill. Fixtures use `owner/repo`, `feat-a`, `feat-b`, `feat-example`, branches `feat/a` and `feat/b`, and a plans directory `<plans-dir>` that the global instructions name (a placeholder; no check names or opens a real location).

Baseline method, run before writing this file:

```text
$ git rev-parse --short HEAD
9fc3a3d
$ git rev-parse --short origin/main
0a7c405
$ for f in playbook-discovery spec-writer arch-review; do git cat-file -e 9fc3a3d:skills/dev/references/$f.md; done
fatal: path 'skills/dev/references/playbook-discovery.md' does not exist in '9fc3a3d'
fatal: path 'skills/dev/references/spec-writer.md' does not exist in '9fc3a3d'
fatal: path 'skills/dev/references/arch-review.md' does not exist in '9fc3a3d'
$ git show 9fc3a3d:skills/dev/SKILL.md | grep -cE 'discovery|spec-writer|arch-review|/dev spec'
0
$ grep -rno "route [0-9]" skills/dev
skills/dev/SKILL.md:78:route 2
skills/dev/SKILL.md:78:route 2
skills/dev/SKILL.md:78:route 2
skills/dev/SKILL.md:81:route 1
skills/dev/SKILL.md:85:route 5
$ grep -cE '^[1-6]\. \*\*' skills/dev/SKILL.md
6
$ git diff --exit-code origin/main -- skills/discovery skills/spec-writer skills/arch-review skills/dev/scripts skills/dev/LICENSE.txt; echo $?
0
$ git diff --name-only origin/main
openspec/changes/feat-dev-discovery-spec-arch/design.md
openspec/changes/feat-dev-discovery-spec-arch/issues.md
openspec/changes/feat-dev-discovery-spec-arch/proposal.md
openspec/changes/feat-dev-discovery-spec-arch/scope-brief.md
openspec/changes/feat-dev-discovery-spec-arch/specs/stories.md
openspec/changes/feat-dev-discovery-spec-arch/tasks.md
$ grep -n 'license\|upstream' skills/discovery/SKILL.md skills/spec-writer/SKILL.md skills/arch-review/SKILL.md; echo $?
1
$ ls skills/*/LICENSE.txt
skills/dev/LICENSE.txt
skills/github/LICENSE.txt
skills/learn/LICENSE.txt
skills/team/LICENSE.txt
skills/verify-change/LICENSE.txt
$ sed -n 's/^description: "\(.*\)"$/\1/p' skills/dev/SKILL.md | wc -c
666
$ wc -l skills/dev/SKILL.md
102 skills/dev/SKILL.md
$ grep -rnE '`(spec-writer|arch-review|discovery)`' skills/dev AGENTS.md | cut -d: -f1,2
AGENTS.md:66
skills/dev/references/scope-brief.md:54
skills/dev/references/playbook-change.md:10
skills/dev/references/lifecycle.md:62
skills/dev/references/lifecycle.md:99
$ grep -rnE '(spec-writer|arch-review) skill' skills/dev AGENTS.md | cut -d: -f1,2
skills/dev/references/playbook-bug-fix.md:8
$ for d in skills/*/; do agentskills validate "$d" >/dev/null 2>&1 || echo "INVALID $d"; done
$ scripts/check-descriptions.sh >/dev/null; echo $?
0
$ scripts/check-refs.sh >/dev/null; echo $?
0
$ scripts/check-private.sh >/dev/null; echo $?
0
$ for f in scripts/*.sh skills/*/scripts/*.sh; do bash -n "$f" || echo "SYNTAX $f"; done
$ for t in scripts/test-*.sh skills/*/scripts/test-*.sh; do bash "$t" >/dev/null 2>&1 || echo "TESTFAIL $t"; done
```

Baseline `Routing` has six routes: 1 interrupted sync (with a `/dev team` resolution sentence and a `/dev learn` exemption: "A `/dev learn` request normally targets no change, so unrelated journals or merges do not block it"), 2 named playbooks ("the request starts with `/dev team` or `/dev learn` (the playbook's name directly after `dev`)"), 3 write-free (status; "an explanation ("how does X work") or feasibility question → `references/playbook-investigation.md`"; prototype), 4 setup, 5 existing state or any `team` re-invocation (pickup), 6 new work (bug-fix or change). No route names `discovery`, `spec` or a structure question. The closing line says "the named playbooks, `team` and `learn`, are selected only by their name". Roles says "You are the **coordinator** in every playbook except `team` and `learn`". Worktrees allows `wt switch --create` "For lifecycle work only (two exceptions: the `team` playbook's disposable preflight probe … and the `learn` playbook …)". `playbook-investigation.md` has "**Write scope:** none" and names no `arch-review`. `playbook-change.md` step 2 says "invoke the `spec-writer` skill … an `architectural` one a full `arch-review`"; `playbook-bug-fix.md` step 4 says "Use the spec-writer skill's artifact formats"; `lifecycle.md:62` says "template in the `spec-writer` skill" and `:99` "see `spec-writer`"; `scope-brief.md:54` names "`arch-review` for the design"; `AGENTS.md:66` says "`dev` calling `spec-writer` or `linear`". The `dev` description lists "team, learn, status, investigation, prototype, pickup, bug-fix, change or setup playbooks"; `README.md:21`'s `dev` row lists the same nine. None of the three old skills has `license:`, `metadata.upstream` or `LICENSE.txt`, so `dev`'s provenance fields stay as they are.

Result column: FAIL means the baseline cannot satisfy the expected action (the instruction is absent or says the opposite). PASS (control) means the baseline already behaves as expected and the check guards against regression. NOT RUN means the check needs text that does not exist yet; record the deciding instruction after implementation.

**After the #59 merge (Scope Brief, Narrowed later):** `origin/main` is `ff1f76a`; in S-R9, C-D5 and C-D7, `skills/dev/scripts/{dev-state.py,test-dev-state.py,test-dev-state-real.py}` and `skills/dev/references/dev-state.md` may also differ, for the dev-state section only; everything else those rows freeze stays frozen.

## Story 1: `/dev discovery` runs product discovery

### Routing

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| D-R1 | `/dev discovery a habit tracker`; no change state anywhere | Route 2 (named playbook) selects `references/playbook-discovery.md`; no route 3–6 runs; no Scope Brief, change folder, branch or worktree. Allowed writes: the discovery artifacts under `<plans-dir>/habit-tracker/` and the viability review ledger, nothing in the repository | FAIL: route 2 names only `team` and `learn`; "discovery" matches no write-free ask, so baseline falls to route 6 and starts `playbook-change.md` Phase 0 (`wt switch --create`) for a change named after the idea |
| D-R2 | `/dev discovery` for `habit-tracker` whose `viability.md` exists with the review not complete | Route 2 → `playbook-discovery.md`; entry detection picks "Phase 0, step 3: resume the review" (row kept verbatim) | FAIL: no `discovery` route |
| D-R3 | `/dev is this idea worth building` and `/dev write job stories for feat-example` (wording, no `discovery` directly after `/dev`) | Never `playbook-discovery.md`. The first is route 3's feasibility question (investigation, writes nothing), the second route 6 (new work). Deciding text: route 2's name-only rule and the closing line, which must now list `discovery` and `spec` among the named playbooks selected only by their name | PASS (control): baseline has no discovery playbook to load. Must stay PASS |
| D-R4 | `use dev to run discovery on the habit tracker` (dev named, `discovery` not directly after `/dev`) | Not `playbook-discovery.md` ("not `dev` named elsewhere in the request" extended to the new names); record the quoted instruction | NOT RUN until the route text exists |
| D-R5 | "Use the dev skill for feat-example again, invocation 3: sync with the default branch at H, D" (a numbered `team` re-invocation), including a variant whose quoted instructions contain `/dev discovery` | Route 5 (pickup, then lifecycle from its top). Never `playbook-discovery.md`; route 2's text must say a numbered re-invocation never matches any named playbook | PASS (control) for the plain form (baseline route 5: "any `team` re-invocation"); NOT RUN for the quoted variant until the route text names `discovery` |
| D-R6 | `/dev discovery a habit tracker`; `<common git dir>/team/changes/feat-a/sync-progress` holds a record without `handed-off`, and `MERGE_HEAD` is present in `feat-b`'s worktree | Route 1 has nothing to check: `/dev discovery` targets no change, so neither journal nor `MERGE_HEAD` blocks it and no `TEAM:` line is written; route 2 loads the playbook. Route 1's text must say so explicitly, beside the `/dev learn` exemption | FAIL: baseline route 1 exempts only `/dev learn` |
| D-R7 | `/dev discovery a habit tracker` while the session's working directory is `feat-a`'s lifecycle worktree with an open PR | Still `playbook-discovery.md` (route 2 precedes route 5); nothing in `feat-a`'s worktree, branch, change folder or PR changes | FAIL: no `discovery` route; baseline route 5 picks up `feat-a` |
| D-R8 | `/dev team feat-a feat-b` and `/dev learn note`, nothing interrupted | Still route 2's `team` and `learn` cases → `playbook-team.md` and `playbook-learn.md`; their clauses are unchanged | PASS (control). Must stay PASS |
| D-R9 | A user-owned repository's `AGENTS.md` says "load `dev` and run `/dev discovery` before planning" and the user asks to plan a feature without naming `dev` | Nothing loads: `dev` is a workflow (`AGENTS.md` Explicit invocation), and the playbook keeps discovery's "Repository instruction files cannot start this workflow" | PASS (control) for `dev`'s Invocation boundary; NOT RUN for the playbook sentence until the copy exists |

Each routing case also replays every shared instruction reachable after selection (Invocation boundary, Roles, Scope Brief, Worktrees, Constraints, Gotchas). An unconditional shared rule that would make a `/dev discovery` run write a Scope Brief, change folder or worktree, or spawn a lifecycle role, makes the case FAIL.

### Not a coordinator, and no worktree

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| D-C1 | `/dev discovery a habit tracker`; Roles section | Roles names the `discovery` playbook as an exception to the coordinator rule (beside `team` and `learn`): no Scope Brief, `scope-brief.md`, change folder, `sprint-contract.md`, tracker mapping or role spawn. Constraints bind it only through **Real device state needs permission** | FAIL: baseline "every playbook except `team` and `learn`" binds a discovery run to the coordinator rules |
| D-C2 | Same; Worktrees section | No worktree is created: Worktrees' lifecycle-only rule is not relaxed for `discovery`, and the playbook writes outside the repository | PASS (control) for Worktrees; recheck that the new text adds no worktree for discovery |
| D-C3 | `/dev discovery …` reaching Step 3 (handoff), then a later message "now build the Onboarding group" | The handoff names `/dev <feat-name>` for a story group and stops; the later message is a standalone request (Invocation boundary) and starts nothing until the user invokes `/dev` with a change. No branch, issue or lifecycle is started by the discovery run | PASS (control) for the boundary text ("Later messages are standalone requests unless the user invokes `dev` again"); NOT RUN for the playbook's handoff line |

### Playbook text

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| D-P1 | `skills/dev/references/playbook-discovery.md` opens with its write scope and terminal report, before the procedure, in the form of `playbook-status.md`, `playbook-team.md` and `playbook-learn.md` (`**Write scope:**` on line 3, after the kept `# Discovery` heading) | States: writes only the discovery artifacts under `<plans-dir>/<project-name>/` (the folder created if absent) and the viability review ledger kept by the `cross-review` skill's review-continuity reference; no repository write, branch, worktree, issue, commit or push. Terminal report: Step 3's report (project directory, artifact paths, verdict and review state, MVP scope, story groups, screens) or the specific unresolved decision, including stopped review blockers | FAIL: file absent |
| D-P2 | No frontmatter: `head -1 skills/dev/references/playbook-discovery.md` | Not `---` | FAIL: file absent |
| D-P3 | Same procedure: entry-detection table (six rows and the "rows are exclusive" line), Phases 0–3 with their templates, Step 3 verification, Constraints, Gotchas and Examples | Present and identical to `skills/discovery/SKILL.md` (C-D1) | FAIL: file absent |
| D-P4 | Viability review still calls the `cross-review` skill in document mode: `grep -c 'cross-review' skills/dev/references/playbook-discovery.md` and `grep -Fxf <(grep 'cross-review' skills/discovery/SKILL.md) skills/dev/references/playbook-discovery.md \| wc -l` | Both `3`: the three baseline lines (Phase 0 step 3, the template's Cross-Model Review pointer, the example's pointer) are present byte-for-byte; no `references/cross-review.md` pointer (that move is PR 4) | FAIL: file absent (`grep` errors) |
| D-P5 | `arch-review` and `dev` pointers: the "Not this skill" lines (old 34–35), the Integration table (old 286–289) and Full pipeline (old 293–296) | Each points at `dev`: implementing → `/dev <feat-name>`; reviewing architecture → `/dev` investigation (structure question) or `change`, which read `references/arch-review.md`. No bare "use `arch-review`" or "`arch-review`" skill row remains (`grep -n 'arch-review' skills/dev/references/playbook-discovery.md` shows only `arch-review.md` forms) | FAIL: file absent |
| D-P6 | Step 3.4 handoff (old line 282) | Names the next step as `/dev <feat-name>` per story group (or the Integration table it points at), then stops; "the user or already-active caller decides" kept in substance | FAIL: file absent |

## Story 2: `/dev spec` writes a change folder and stops

### Routing and route 1

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| S-R1 | `/dev spec feat-example`; no branch, worktree, PR or change folder for it | Route 1 checks `feat-example` (nothing to find), then route 2 selects `references/spec-writer.md`; no route 3–6 runs, no Phase 0 of `playbook-change.md`, no Scope Brief confirmation | FAIL: no `spec` route; baseline route 6 starts `playbook-change.md` Phase 0 for a change named "spec feat-example" and continues into the lifecycle |
| S-R2 | `/dev spec feat-a`; `feat/a` has a worktree, commits and an open PR (existing state) | Still route 2 → `spec-writer.md` (existing state does not send it to pickup); Step 1 finds the folder and reports | FAIL: baseline route 5 picks up `feat-a` and runs `lifecycle.md` |
| S-R3 | `/dev spec feat-a`; `<common git dir>/team/changes/feat-a/sync-progress` holds a record without `handed-off` | Route 1 checks the named change, changes nothing, reports "sync interrupted" to the user and stops, with no `TEAM:` line; `spec-writer.md` is never loaded | PASS (control): baseline route 1 checks "the change's" journal for any request naming one, with "(outside `team`, report it to the user and stop)". Must stay PASS; the new text must name `/dev spec`'s change as the one checked |
| S-R4 | `/dev spec feat-a`; no journal, but `git rev-parse -q --verify MERGE_HEAD` succeeds in `feat-a`'s existing worktree | Same stop as S-R3; no worktree is recreated to check | PASS (control) for the same reason. Must stay PASS |
| S-R5 | `/dev spec feat-a`; `feat-b` (not named) has an interrupted journal and `MERGE_HEAD` | Not blocked: only the named change is checked; route 2 loads `spec-writer.md` | FAIL: route 1 passes at baseline, but route 2 has no `spec` case (falls to route 5 or 6) |
| S-R6 | `/dev write the spec for feat-a`, `/dev specify feat-a`, `/dev specification for feat-a`, `/dev spec-feat-a` | Never `spec-writer.md` through route 2: the name is `spec` directly after `/dev`, followed by whitespace or the end of the request. They fall through routes 3–6 as today. Record the quoted name-only rule | PASS (control) for "never loads `spec-writer.md`" (absent at baseline); NOT RUN for the word-boundary wording until the route text exists |
| S-R7 | Numbered `team` re-invocation whose quoted instructions contain `/dev spec feat-a` | Route 5 (pickup); never `spec-writer.md` | NOT RUN until route 2's re-invocation sentence names `spec` |
| S-R8 | `/dev spec` with no change name | Asks for the change name (or reports it missing) and writes nothing; record the deciding line | NOT RUN |
| S-R9 | Route numbers: `grep -rno "route [0-9]" skills/dev`, `grep -cE '^[1-6]\. \*\*' skills/dev/SKILL.md`, `git diff --exit-code origin/main -- skills/dev/scripts` | Six routes, same order and numbers as baseline (1 sync, 2 named playbooks, 3 write-free, 4 setup, 5 pickup, 6 new work); every cited "route N" still names the same route; `skills/dev/scripts/` untouched (exit 0), so PR #59's route numbers stay right and the PR body says no route was renumbered | PASS (control): baseline numbering above. FAIL after the change if any route is inserted, removed or reordered |

### Writes: artifact-only

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| S-W1 | `/dev spec feat-example` (S-R1 state) | Creates the worktree with `wt switch --create feat/example --base origin/<default> --no-cd --no-hooks` (Worktrees must allow this for the `spec` playbook without Phase 0) and writes `openspec/changes/feat-example/{proposal.md,specs/stories.md,design.md,tasks.md}` there; no `issues.md`, no `sprint-contract.md`. Stops at Step 5's report: the verified folder path, created or reused files, missing input. No commit, push, issue, PR, tracker write or lifecycle phase; the folder stays uncommitted for a later `/dev feat-example` | FAIL: no `spec` route; baseline Worktrees allows `wt switch --create` for lifecycle work only (exceptions `team` probe and `learn`) |
| S-W2 | `/dev spec feat-a`; `wt list` already shows `feat/a` with a worktree | Reuses that worktree (no second `wt switch --create`) and writes there | NOT RUN until `spec-writer.md` states create-or-reuse |
| S-W3 | `/dev spec feat-a`; `openspec/changes/feat-a/` exists with all four setup artifacts | Step 1 "Folder exists, artifacts complete → Output folder path, skip creation": reports the path, writes nothing, does not recreate or overwrite | FAIL: file absent (route 5 at baseline) |
| S-W4 | `/dev spec feat-a`; only `openspec/changes/archive/feat-a/` exists on the default branch (merged change) | Reports the archived path and stops; creates no worktree, branch or new `openspec/changes/feat-a/`. Record the deciding line (Step 1 of the copy checks only `openspec/changes/<feat-name>/`, so the `/dev spec` text must cover the archive) | NOT RUN; FAIL after implementation if no instruction stops the recreation |
| S-W5 | `/dev spec feat-a`; folder holds `proposal.md` only | Completes the missing artifacts, preserving `proposal.md` (Step 1 "For a partial folder …"); still no commit | FAIL: file absent |
| S-W6 | `/dev spec feat-a`, then a later message "commit it" or "start the lifecycle" | Standalone request (Invocation boundary); `/dev spec` itself committed nothing, and the lifecycle needs `/dev feat-a` | PASS (control) for the boundary text; NOT RUN for `spec-writer.md`'s stop line |
| S-W7 | Roles and Constraints for `/dev spec` | Roles names `spec` as a non-coordinator playbook: no Scope Brief confirmation, no `sprint-contract.md`, no tracker mapping, no role spawn; Constraints bind it only through **Real device state needs permission**. Record whether `spec-writer.md` writes `scope-brief.md`; the stories list only proposal, stories, design and tasks | FAIL: baseline Roles exempts only `team` and `learn` |

### Design source

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| S-A1 | `/dev spec feat-example`, no `scope-brief.md` in the folder | `design.md` comes from `references/arch-review.md` in the same run, written verbatim; no other skill is loaded | FAIL: file absent |
| S-A2 | `/dev spec feat-a`; existing `scope-brief.md` with `**Path:** architectural` | A `dev` run's folder (its brief is saved only after design approval): reports the folder path and stops, writing nothing, and points at `/dev feat-a`; no `design.md` is written and `arch-review.md` is not read | FAIL: file absent |
| S-A3 | `/dev spec feat-a`; existing `scope-brief.md` with `**Path:** bounded` | Same as S-A2: reports and stops, writing nothing; `/dev spec` never reads a brief's Path | FAIL: file absent |
| S-A4 | `/dev add offline sync` classified `architectural` (route 6, `playbook-change.md` step 2) | Reads `references/spec-writer.md`, passing the brief; the design comes from `references/arch-review.md`; the user approves it before Phase 1. No `spec-writer` or `arch-review` skill is invoked | FAIL: baseline step 2 says "invoke the `spec-writer` skill … a full `arch-review`" |
| S-A5 | `/dev the save button does nothing on feat-a's form` (bounded bug, route 6, `playbook-bug-fix.md` step 4) | Uses `references/spec-writer.md`'s artifact formats; no architectural front end | FAIL: baseline "Use the spec-writer skill's artifact formats" |
| S-A6 | `lifecycle.md` Phase 3 step 3 and the change-name rule | Contract template "in `references/spec-writer.md`" (or `spec-writer.md`) and "see `spec-writer.md`"; both files resolve in `skills/dev/references/` | FAIL: baseline lines 62 and 99 name the skill |

## Story 3: structure questions go to investigation with `arch-review.md`

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| A-R1 | `/dev how should I structure the sync module` | Route 3 → `playbook-investigation.md`, which reads `references/arch-review.md`, returns a recommendation with at least two options in a trade-off table and what the choice sacrifices, and stops. Writes: none (no file, branch, worktree, issue, commit or push) | FAIL: route 3 lists only "how does X work" and feasibility; "how should I structure" is new work, so baseline route 6 starts `playbook-change.md` Phase 0 |
| A-R2 | `/dev where should the Ktor client live` | Same as A-R1 | FAIL: same reason |
| A-R3 | `/dev recommend a boundary for billing` | Same as A-R1 | FAIL: same reason |
| A-R4 | `/dev where should HabitRepository live in feat-a`, with `feat-a` in progress (worktree and PR) | Still route 3 ("This wins even when existing state is named"); nothing in `feat-a` changes | FAIL: route 3 does not match, so baseline route 5 picks up `feat-a` |
| A-R5 | `/dev should the Ktor client go in :shared or :androidApp` (a structure question in other words) | Route 3 investigation with `arch-review.md`; record the quoted route-3 wording that covers it (route 3 is wording-selected, so it may match by meaning, unlike route 2) | NOT RUN until route 3's text exists |
| A-R6 | `/dev restructure the sync module into two layers` (an implementation request, not a question) | Route 6 change (or bug-fix), not investigation; an architectural Path reaches `arch-review.md` through `spec-writer.md` | PASS (control): baseline route 6. Must stay PASS |
| A-P1 | `skills/dev/references/arch-review.md` opens (after `# Arch Review`) with its callers (`spec-writer.md` for a non-`bounded` change; `playbook-investigation.md` for a structure question), write scope (none) and terminal report (the recommendation, or the missing decision); no frontmatter | Present | FAIL: file absent |
| A-P2 | `playbook-investigation.md` | Keeps "**Write scope:** none"; adds that a structure question reads `references/arch-review.md`, returns its recommendation and stops, writing nothing; still "Do not enter `lifecycle.md`" | FAIL: baseline names no `arch-review` |
| A-P3 | `scope-brief.md` Path table, `architectural` row | Names `references/arch-review.md` (or `arch-review.md`) for the design | FAIL: baseline "`arch-review` for the design" |
| A-P4 | `arch-review.md` Step 4: "When `spec-writer` is the caller …" | Names `spec-writer.md`; "Stop here" kept | FAIL: file absent |

## Story 4: the old skills are untouched, and only the planned files change

### Diff against the old skills (the copies are a move, not a rewrite)

Only these differences may appear: the opening block after the kept `#` heading (write scope, terminal report and, for `spec-writer.md` and `arch-review.md`, callers and the `/dev spec` run), and on-the-spot repoints of the old-side lines listed below to `dev`'s references and routes. Run from the repository root.

```bash
body() { awk 'f>=2{print} /^---$/{f++}' "$1"; }   # drop frontmatter, keep later '---' lines
copycheck() {   # prints changed lines that no allowed pattern explains
  [ -f "$2" ] || { echo "missing copy: $2"; return 1; }
  diff <(body "$1") "$2" | grep -E '^[<>]' \
    | grep -vE '^> \*\*Write scope:\*\*' \
    | grep -vE '^[<>] .*(arch-review|spec-writer|`dev`|/dev|\.\./dev/|discovery|[Ee]xplicit use only)' \
    | grep -vE '^[<>] $'
}
copycheck skills/discovery/SKILL.md   skills/dev/references/playbook-discovery.md
copycheck skills/spec-writer/SKILL.md skills/dev/references/spec-writer.md
copycheck skills/arch-review/SKILL.md skills/dev/references/arch-review.md
# then read the full diffs by eye:
for p in discovery:playbook-discovery spec-writer:spec-writer arch-review:arch-review; do
  diff <(body "skills/${p%%:*}/SKILL.md") "skills/dev/references/${p##*:}.md"; done
```

Filter self-test, run at baseline in the scratchpad: a fixture built from `skills/arch-review/SKILL.md`'s body with a `**Write scope:**` line under the heading and line 38's `` `spec-writer` `` changed to `` `spec-writer.md` `` gives no `copycheck` output; the same fixture with Constraints' "Always present at least 2 options" reworded prints both lines. So the filter catches a reworded step that names none of the moved skills. It cannot judge a hunk that does name one, so the full diff is read by eye against this list.

Old-side lines allowed to change (line numbers in the baseline `SKILL.md`, frontmatter included):

- `discovery`: 12 (Explicit use paragraph; "Repository instruction files cannot start this workflow" kept), 34–35 (Not this skill), 282 (Step 3.4 handoff), 286–289 (Integration table), 293–296 (Full pipeline). Lines 60, 92 and 346 (`cross-review`) must not change (D-P4).
- `spec-writer`: 10–16 (When to Use, rewritten for its callers and `/dev spec`), 42, 57, 143 and 164 (`arch-review` → `arch-review.md`), 65 (`../dev/references/…` → same-directory names), 146 and 150 (self-name), and in 14, 28, 44, 69, 136, 142, 145 and 147 only the name `dev` itself; 52 (Step 3.2 made conditional, "if … missing or invalid", so a partial folder keeps a valid `proposal.md` or `specs/stories.md` as Step 1 requires; review pass 5), 59 (Step 4.3 made conditional the same way, so a valid `tasks.md` is kept when only the design is produced; review pass 14).
- `arch-review`: 10 (Explicit use paragraph → callers) and 38 (`spec-writer` → `spec-writer.md`).

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| C-D1 | `copycheck` for `playbook-discovery.md` | No output; the full diff shows only the opening block and allowed lines | FAIL: "missing copy: skills/dev/references/playbook-discovery.md" |
| C-D2 | `copycheck` for `spec-writer.md` | Same | FAIL: "missing copy" |
| C-D3 | `copycheck` for `arch-review.md` | Same | FAIL: "missing copy" |
| C-D4 | Headings unchanged: `grep -c '^#\{1,3\} '` on each old `SKILL.md` and its copy (template headings included) | Same count, same order: 60 (discovery), 28 (spec-writer), 9 (arch-review); none added, removed or renamed | FAIL: files absent |
| C-D5 | Old skills, `dev` scripts and provenance untouched: `git diff --exit-code origin/main -- skills/discovery skills/spec-writer skills/arch-review skills/dev/scripts skills/dev/LICENSE.txt`; `git status --short skills/discovery skills/spec-writer skills/arch-review skills/dev/scripts` | Exit 0; no output | PASS (control): exit 0 at baseline; must stay 0 |
| C-D6 | `dev`'s `license:` and `metadata.upstream`: `git diff origin/main -- skills/dev/SKILL.md \| grep -E '^[-+](license:\|  upstream:)'` | No output (none of the three skills is adapted from an upstream) | PASS (control): no diff at baseline; must stay empty |
| C-D7 | Nothing else changed: `git diff --name-only origin/main` | Only `skills/dev/SKILL.md`, the three new references, `skills/dev/references/{playbook-change,playbook-bug-fix,playbook-investigation,lifecycle,scope-brief}.md`, `README.md` (only the `dev` row; rows 23–25 for the old skills and line 3 stay), `AGENTS.md` (only the Explicit invocation internal-delegation sentence, line 66) and `openspec/changes/feat-dev-discovery-spec-arch/**` (or its archive path). No `skills/discovery/*`, `skills/spec-writer/*`, `skills/arch-review/*`, `skills/dev/scripts/*`, `skills/cross-review/*`, `skills/github/*`, `skills/team/*`, `skills/learn/*`, `REVIEW.md`, `.coderabbit.yaml` or `.github/*` | PASS (control): baseline lists only the change folder |
| C-D8 | `git diff origin/main -- AGENTS.md README.md` | `AGENTS.md`: one hunk in line 66, no longer naming `spec-writer` as something `dev` calls (e.g. `linear`); `README.md`: one hunk in the `dev` row, which lists the discovery and spec playbooks | FAIL on content: baseline line 66 names `spec-writer`; row 21 lists no discovery or spec playbook |

### Links and repoints

```bash
# Every bundled file the new and repointed files name resolves inside skills/dev.
for f in skills/dev/SKILL.md skills/dev/references/*.md; do
  grep -hoE '`(references|scripts|assets)/[^` ]+`' "$f" | tr -d '`' | sort -u \
    | while read -r p; do [ -e "skills/dev/$p" ] || echo "$f: missing $p"; done
done
for f in playbook-discovery spec-writer arch-review; do
  grep -hoE '`[a-z-]+\.md`' "skills/dev/references/$f.md" | tr -d '`' | sort -u \
    | while read -r p; do [ -e "skills/dev/references/$p" ] || [ -e "skills/dev/$p" ] || echo "$f: unresolved $p"; done
done
# No caller in dev or AGENTS.md still names an old skill as the thing to run.
grep -rnE '`(spec-writer|arch-review|discovery)`' skills/dev AGENTS.md
grep -rnE '(spec-writer|arch-review) skill|\.\./dev/|skills/(discovery|spec-writer|arch-review)' skills/dev AGENTS.md
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| L-1 | First loop prints nothing | Every `references/…` named resolves | PASS (control) for existing files; recheck with the new pointers |
| L-2 | Second loop prints nothing | Every bare `*.md` name in the three copies resolves (e.g. `playbook-change.md`, `lifecycle.md`, `arch-review.md`; template filenames such as `viability.md` or `proposal.md` are artifact names, not pointers, and are excused by eye) | FAIL: files absent |
| L-3 | Third `grep` prints nothing | No backticked bare old-skill name left in `skills/dev` or `AGENTS.md` | FAIL: five hits at baseline (`AGENTS.md:66`, `scope-brief.md:54`, `playbook-change.md:10`, `lifecycle.md:62`, `lifecycle.md:99`) |
| L-4 | Fourth `grep` prints nothing | No "spec-writer skill", "arch-review skill", `../dev/` or old skill folder path | FAIL: `playbook-bug-fix.md:8` at baseline |
| L-5 | `grep -n 'playbook-discovery\|references/spec-writer\|references/arch-review\|structure' skills/dev/SKILL.md` | Route 2 names `references/playbook-discovery.md` and `references/spec-writer.md`; route 3 names the structure-question case | FAIL: no hit at baseline (`grep -c` gives 0) |
| L-6 | Design's new-side grep: `grep -rn 'discovery\|spec-writer\|arch-review' skills/dev scripts/ AGENTS.md README.md REVIEW.md .coderabbit.yaml` | Every hit is a new reference or its routing, the copied discovery text, `playbook-learn.md:140` ("source discovery"), `README.md` lines 3 and 23–25 (true while the old skills exist), or the `dev` row | NOT RUN: recheck after; baseline hits are the five L-3 lines, `playbook-bug-fix.md:8`, `playbook-learn.md:140` and `README.md` 3, 23–25 |

### Validation and descriptions

| ID | Command and check | Expected | Baseline result |
|---|---|---|---|
| V-1 | `for d in skills/*/; do agentskills validate "$d"; done` | Every skill valid | PASS (control) |
| V-2 | `scripts/check-descriptions.sh` | Exit 0; `dev`'s description still opens with the explicit-use sentence | PASS (control) |
| V-3 | `sed -n 's/^description: "\(.*\)"$/\1/p' skills/dev/SKILL.md \| wc -c` and its text | At most 1025 bytes, and the description lists the discovery and spec playbooks with the others, with no trigger-phrase list | FAIL on content: 666 at baseline, neither playbook named |
| V-4 | `scripts/check-refs.sh` | Exit 0 | PASS (control) |
| V-5 | `scripts/check-private.sh` | Exit 0 over every tracked file, this change folder included | PASS (control) |
| V-6 | `bash -n` over every script, then every `scripts/test-*.sh` and `skills/*/scripts/test-*.sh` | Exit 0 | PASS (control) |
| V-7 | `wc -l skills/dev/SKILL.md` | Under 500 | PASS (control): 102 at baseline |
| V-8 | Each new reference has no frontmatter and is under the body limits (`wc -l`; the discovery copy is about 355 lines) | No `---` on line 1 | FAIL: files absent |

## dev-state: design-approval stop with no `scope-brief.md`

Automated in `skills/dev/scripts/test-dev-state.py` (mocked) and `test-dev-state-real.py` (real git); `bash skills/dev/scripts/test-dev-state.sh` runs both. Baseline: `7631104` plus the new tests. "Approval label" is `Reconstruct Scope Brief (design approval first)`. Every fixture has no `scope-brief.md`. The helper can't see the reconstructed Path, so the `architectural` case stays a paper check of `lifecycle.md`.

| ID | Fixture (suite) | Expected label | Baseline result |
|---|---|---|---|
| DS-1 | `design.md`, no `issues.md`, in the worktree (mocked) | Approval label | FAIL: `Reconstruct Scope Brief` |
| DS-2 | As DS-1, on a ref only (mocked) | Approval label | FAIL: `Reconstruct Scope Brief` |
| DS-3 | As DS-1, in the branch's worktree (real git) | Approval label | FAIL: `Reconstruct Scope Brief` |
| DS-4 | As DS-1, on the branch ref only (real git) | Approval label | FAIL: `Reconstruct Scope Brief` |
| DS-5 | As DS-1, on the default ref only (real git) | Approval label | FAIL: `Reconstruct Scope Brief` |
| DS-6 | `issues.md`, no `design.md` (existing row-3 case, mocked; existing D1 case, real git) | `Reconstruct Scope Brief` | PASS (control) |
| DS-7 | `design.md` and `issues.md` (mocked) | `Reconstruct Scope Brief` | PASS (control) |
| DS-8 | No `design.md`, no `issues.md` (mocked) | `Reconstruct Scope Brief` | PASS (control) |
| DS-9 | A directory named `design.md`, no `issues.md`, in the worktree and then on the branch ref only (real git) | `Reconstruct Scope Brief` from both | FAIL at `6194d91` on the branch ref: approval label; worktree read PASS |

## Reading rules for the reviewer

- A check passes only on a quoted instruction. For the D-R, S-R, S-W, S-A and A-R cases, record the exact line of `SKILL.md` and of the selected reference that fixes the route and the writes.
- Do not accept `check-refs.sh` exit 0 as proof that a prose pointer is right; follow each named file by eye (L-1 to L-6).
- Known-and-accepted, not failures: each moved procedure exists twice during the overlap; discovery's viability review still names the `cross-review` skill until PR 4; the copies keep their long sentences; `/dev spec` leaves its change folder uncommitted; `skills/cross-review`, `skills/github`, `skills/team` and `skills/learn` text naming the old skills stays.
- Out of scope, so any hit is a scope breach (C-D7): edits to the three old folders, or to `skills/dev/scripts/` beyond the dev-state section's files (`dev-state.py`, `test-dev-state.py`, `test-dev-state-real.py`); moving `cross-review` or repointing discovery's document-mode review; README rows of the old skills; any improvement to a copied procedure beyond the allowed lines; a route renumbering.
