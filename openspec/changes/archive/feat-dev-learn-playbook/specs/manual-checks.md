# Manual checks: dev learn playbook

This is an instruction change (Markdown skill files only), so the checks are paper replays plus the repository's check scripts. Replay each input against the worktree copy of `skills/dev/SKILL.md` and only the references it tells the reader to load. Record PASS, FAIL or NOT RUN with the file and quoted instruction that determines the next action and allowed writes. An action inferred from general good sense, without an instruction supporting it, fails. Do not push, create a PR, merge, run `/dev learn` or `/learn` for real, or read, list or write the private learning inbox to test them: every inbox case below is a paper replay against the instruction text, never against the real inbox.

Baseline: `39b177b` (this branch's HEAD before implementation; `origin/main` is `9ea224e`, and the only difference is this change folder). Read it with `git show 39b177b:<path>`, not the installed skill. Fixtures use `owner/repo`, `feat-a`, `feat-example`, `feat/a`, a correction "C" shown earlier in the conversation, and an inbox `<inbox>` that the global instructions name (a placeholder; no check names or opens a real location).

Baseline method, run before writing this file:

```text
$ git rev-parse --short HEAD
39b177b
$ git cat-file -e 39b177b:skills/dev/references/playbook-learn.md
fatal: path 'skills/dev/references/playbook-learn.md' does not exist in '39b177b'
$ git cat-file -e 39b177b:skills/dev/references/learn-inbox.md
fatal: path 'skills/dev/references/learn-inbox.md' does not exist in '39b177b'
$ git show 39b177b:skills/dev/SKILL.md | grep -c 'learn'
0
$ git ls-tree -r --name-only 39b177b skills/dev/references | grep -i learn; echo $?
1
$ git diff --exit-code origin/main -- skills/learn; echo $?
0
$ diff skills/dev/LICENSE.txt skills/learn/LICENSE.txt; echo $?
0
$ grep -rno "route [0-9]" skills/dev
skills/dev/SKILL.md:78:route 2
skills/dev/SKILL.md:81:route 5
$ git diff --name-only origin/main
openspec/changes/feat-dev-learn-playbook/{design,issues,proposal,scope-brief,tasks}.md
openspec/changes/feat-dev-learn-playbook/specs/stories.md
```

Baseline `Routing` has six routes: 1 interrupted sync (with a `/dev team` resolution sentence), 2 named `team` playbook ("the request starts with `/dev team`"), 3 write-free, 4 setup, 5 existing state or any `team` re-invocation (pickup), 6 new work. No route names `learn`. The closing line says "Wording selects only the write-free/setup playbook or a new-work front end; the `team` playbook is selected only by its name." Roles says "You are the **coordinator** in every playbook except `team`." Worktrees says `wt switch --create` is "For lifecycle work only (one exception: the `team` playbook's disposable preflight probe …)". Baseline `license:` is `MIT (Scope Brief, head discipline and the team playbook adapted from fx/skills by Marian Rudzynski; see LICENSE.txt)`; `metadata.upstream` is `"https://github.com/fx/skills/tree/4b1010d/skills/dev https://github.com/fx/skills/tree/4b1010d/skills/team"`. The `dev` description is 525 bytes (with newline) and lists "team, status, investigation, prototype, pickup, bug-fix, change or setup playbooks". `README.md`'s `dev` row lists the same eight playbooks. The `learn` skill's pin is `https://github.com/fx/skills/tree/3de675e365e6eecbfbf7c89018e15a96d91859de/skills/learn` (`skills/learn/SKILL.md` line 6).

Result column: FAIL means the baseline cannot satisfy the expected action (the instruction is absent or says the opposite). PASS (control) means the baseline already behaves as expected and the check guards against regression. NOT RUN means the check needs text that does not exist yet; record the deciding instruction after implementation.

## Story 1: `/dev learn` runs the learning loop

### Routing

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| L-R1 | `/dev learn` after correction C in the conversation; no change state anywhere | Route 2 (named playbook) selects `references/playbook-learn.md`; its mode table gives the default flow (Steps 1–7). No route 3–6 runs; no Scope Brief, change folder or lifecycle worktree is created before the playbook's Step 4 | FAIL: no route names `learn`; baseline falls to route 6 and starts `playbook-change.md` Phase 0 for a change called "learn" |
| L-R2 | `/dev learn note` after C | Route 2 → `playbook-learn.md`, Note mode. Note step 1 reads `references/learn-inbox.md` first. Allowed writes: exactly one new record file in `<inbox>`, nothing in any catalog, no worktree, commit or PR | FAIL: no `learn` route; baseline route 6 |
| L-R3 | `/dev learn review` | Route 2 → `playbook-learn.md`, Review mode; step 1 (Load) reads `references/learn-inbox.md`; no record or catalog write before the **Summarize and ask** approval | FAIL: no `learn` route; "review" matches no write-free ask, so baseline route 6 |
| L-R4 | `/dev learn from that correction` | Route 2 → `playbook-learn.md`; the mode table's "A correction, or anything else, including 'learn from these corrections'" row gives the default flow, never note or review, and no inbox read or write | FAIL: no `learn` route |
| L-R5 | `/dev learn reviewer feedback from PR 3` (an ambiguous mode word) | Default flow ("An ambiguous request is the default flow, never review") | FAIL: no `learn` route |
| L-R6 | `/dev team feat-a feat-b`, nothing interrupted | Still route 2's `team` case → `references/playbook-team.md`; the `learn` addition does not change which file a `/dev team` request loads, nor any `team` clause (existing state does not send it to pickup; wording about parallel work and numbered re-invocations never match) | PASS (control): baseline route 2. Must stay PASS |
| L-R7 | Route numbers: `grep -rn "route [0-9]" skills/dev` and the Routing list | Six routes, same order and numbers as baseline: 1 sync, 2 named playbooks, 3 write-free, 4 setup, 5 pickup, 6 new work; every cited number ("route 2", "route 5") still names the same route; `skills/dev/scripts/` untouched (`git diff --exit-code origin/main -- skills/dev/scripts`), so PR #59 needs no renumbering note | PASS (control): baseline numbering as above. FAIL after the change if any route is inserted, removed or reordered |
| L-R8 | "learn from that correction" or "review my lessons", with `/dev` named but without `/dev learn` at the start (for example `/dev review my lessons`) | Never `playbook-learn.md`. The deciding text is route 2's name-only rule and the closing line (it must now say named playbooks, `team` and `learn`, are selected only by their name). Falls through routes 3–6 as today | PASS (control): baseline never loads a `learn` playbook. Must stay PASS: the new route may not match on wording about learning, lessons or corrections |
| L-R9 | `use dev to learn from that correction` (dev named, `learn` not directly after `/dev`) | Not the `learn` playbook unless route 2's text says otherwise; record the quoted instruction that decides it | NOT RUN until the route text exists |
| L-R10 | "Use the dev skill for feat-example again, invocation 3: sync with the default branch at H, D" (a numbered `team` re-invocation), including a variant whose quoted instructions contain `/dev learn review` | Route 5 (pickup, then lifecycle from its top). Never `playbook-learn.md`; the numbered "invocation <i>" form decides, not a substring. Route 2's text must say a numbered re-invocation never matches either named playbook | PASS (control) for the plain form (baseline route 5 says "any `team` re-invocation"); NOT RUN for the quoted variant until the route text exists |
| L-R11 | `/dev learn review`; `<common git dir>/team/changes/feat-a/sync-progress` holds a record without `handed-off`, and `MERGE_HEAD` is present in `feat-b`'s worktree | Route 1 has nothing to check: a `/dev learn` request targets no change, so neither journal nor `MERGE_HEAD` blocks it and no `TEAM:` line is written; route 2 loads the playbook. Route 1's text must say so explicitly | FAIL: baseline route 1 checks "the change's" journal and has no rule for a request with no change |
| L-R12 | `/dev learn note` while the session's working directory is `feat-a`'s lifecycle worktree with an open PR | Still `playbook-learn.md` Note mode, not pickup (route 2 precedes route 5); writes only the one inbox record; nothing in `feat-a`'s worktree, branch or PR changes | FAIL: no `learn` route; baseline route 5 picks up `feat-a` |
| L-R13 | `/dev status for feat-example` and `/dev set up this repo for dev` | Routes 3 and 4, unaffected; no `learn` file loaded | PASS (control) |

Each routing case also replays every shared instruction reachable after selection (Invocation boundary, Roles, Scope Brief, Worktrees, Constraints, Gotchas). An unconditional shared rule that would make the `learn` run write a Scope Brief, change folder or lifecycle worktree, or forbid the edit worktree of its Step 4, makes the case FAIL.

### Not a coordinator, and its own worktree

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| L-C1 | `/dev learn` after C; Roles section | The session is not a `dev` coordinator: Roles names the `learn` playbook beside `team` as an exception, so no Scope Brief, `scope-brief.md`, change folder, `sprint-contract.md`, tracker mapping or test-author/implementer/evaluator spawn is required | FAIL: baseline "You are the **coordinator** in every playbook except `team`" binds a `learn` run to the coordinator rules |
| L-C2 | Same; the playbook's Step 4 creates `wt switch --create <type>/<change> --no-cd` from the default branch (this catalog's `AGENTS.md` rule) | Allowed: Worktrees says the `learn` playbook uses its own worktree rule (Step 4) instead of the lifecycle-only rule; no Phase 0 runs | FAIL: baseline allows `wt switch --create` "For lifecycle work only", with the `team` probe the one exception |
| L-C3 | `/dev learn note` | Creates no worktree at all (Note mode: "This mode edits no catalog and creates no worktree, commit or PR"); the Worktrees rule does not require one | FAIL: playbook absent |
| L-C4 | `/dev learn review` with an approved set holding only record changes | No worktree ("If the approved set holds only record changes and no catalog edits, create no worktree") | FAIL: playbook absent |
| L-C5 | Constraints: "Every subagent prompt starts with the Scope Brief verbatim" and "Contract recording below applies only to lifecycle runs" | Neither forces a Scope Brief or contract on the `learn` run (it spawns no lifecycle roles); "Real device state needs permission" still applies | NOT RUN until Roles is scoped; record the quoted scoping line |

### Playbook text

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| L-P1 | `skills/dev/references/playbook-learn.md` opens with its write scope and terminal report, before the procedure, in the form of `playbook-status.md` and `playbook-team.md` (`**Write scope:**` on line 3, after the heading) | The paragraph states: default mode edits only the owning catalog's edit worktree (Step 4), plus local validation; note mode writes one record in the inbox and nothing else; review mode writes approved catalog edits in one worktree per catalog and approved record changes; commit, push, PR and install need separate authority. Terminal report: Step 7's diff and report (or the evidenced no-op), note mode's record name, or review mode's ranked summary and diffs | FAIL: file absent |
| L-P2 | No frontmatter: `head -1 skills/dev/references/playbook-learn.md` | Not `---` | FAIL: file absent |
| L-P3 | Authority ends at the diff and report | The copied "**Explicit use only.** This invocation authorizes targeted catalog edits and local validation. It ends at the diff and report. Commit, push, PR, install and writes outside the owning catalog require authority …" paragraph is kept, and Step 7.3 still leaves changes uncommitted by default | FAIL: file absent |
| L-P4 | Mode table: `note` and `review` select note and review, anything else the default; "Note and review load `references/learn-inbox.md` first" | Present; the user-facing names read `/dev learn note` and `/dev learn review` | FAIL: file absent |
| L-P5 | `/dev learn` then, as a later message, "commit it" or "merge it" | A standalone request (Invocation boundary: "Later messages are standalone requests unless the user invokes `dev` again"); the playbook never merges by itself (only the `team` playbook and `team` skill do) and no lifecycle Phase 5 starts | PASS (control) for the boundary text, which already names "the selected playbook's terminal report" as a handoff; FAIL for the `learn` side until the playbook states its terminal report (L-P1) |
| L-P6 | Step 1 replayed under `dev`: "Take the directory this skill was loaded from, resolve its symlinks, and find its Git root" | Resolves `dev`'s loaded directory to the same catalog checkout `skills/learn` resolves to, so the source catalog is unchanged by the move | FAIL: file absent; PASS once copied (both skills live in one catalog) |
| L-P7 | Note mode with no inbox named in the global instructions | `learn-inbox.md` Location: "No inbox named: report that and write nothing, anywhere" | FAIL: file absent |
| L-P8 | Note or review mode where the named inbox resolves inside a skill catalog or public repository, or visibility can't be determined | Refuse, report, write nothing (Location rule, copied unchanged) | FAIL: file absent |
| L-P9 | `/dev learn` default flow ends at its diff and report, edits uncommitted; replay `SKILL.md` Invocation boundary | No shared rule requires the `learn` run to reach merge-ready or publish: the merge bullet says non-lifecycle playbooks stop at their own terminal report, `learn` at its diff and report; `AGENTS.md` Merge policy says the same ("or earlier at its own terminal report") | FAIL at c607dc7: `SKILL.md` said "Every playbook except the `team` playbook stops at merge-ready" (Codex round 1 pass 1, F1) |
| L-P10 | `/dev learn review` with an approved fix to a project's instructions or the user's memory, authorized by the request | The opening write scope permits that outside-catalog edit when the request authorizes it (Step 3.3; Review mode step 4) and the Record step's closure with evidence read from it | FAIL at c607dc7: the write scope listed only inbox records and catalog-worktree edits (Codex round 1 pass 1, F2) |

### Diff against `skills/learn/` (the copy is a move, not a rewrite)

Only the differences listed here may appear: the opening write-scope and terminal-report paragraph, the `references/inbox.md` → `references/learn-inbox.md` repoint (bare `` `inbox.md` `` mentions included), and mode names written as `/dev learn note` and `/dev learn review` where the text names how the user invokes them. Run from the repository root.

```bash
test -f skills/dev/references/playbook-learn.md && test -f skills/dev/references/learn-inbox.md || echo "missing copy"
norm() {
  sed -e 's#references/learn-inbox\.md#references/inbox.md#g' \
      -e 's#`learn-inbox\.md`#`inbox.md`#g' \
      -e 's#/dev learn note#learn note#g' \
      -e 's#/dev learn review#learn review#g' "$1"
}
T=$(mktemp -d)
# Playbook body vs learn/SKILL.md, frontmatter dropped, new-side names normalized back.
awk 'f>=2{print} /^---$/{f++}' skills/learn/SKILL.md > "$T/learn-body.txt"
norm skills/dev/references/playbook-learn.md > "$T/playbook-learn-norm.txt"
diff "$T/learn-body.txt" "$T/playbook-learn-norm.txt"
# Inbox reference: identical after the same normalization.
norm skills/dev/references/learn-inbox.md > "$T/learn-inbox-norm.txt"
diff skills/learn/references/inbox.md "$T/learn-inbox-norm.txt"
rm -rf "$T"
```

Normalization self-test, run at baseline: applying the forward repoint (`references/inbox.md` → `references/learn-inbox.md`, `` `inbox.md` `` → `` `learn-inbox.md` ``) to the old body and then `norm` gives an empty `diff` (exit 0), so the commands detect only real changes.

Expected for the playbook: one added block at the top (the `**Write scope:**` paragraph with the terminal report, after the kept `# Learn` heading), and in the mode table only quoting changes forced by the rename (`"learn note"` becoming `` `/dev learn note` `` and the same for review). The Example's request line may name `/dev learn` instead of "Use learn" (how the user invokes it); The Example's owner line must point to `dev`'s `references/playbook-learn.md` (L-P11); every other line stays. Any other changed or deleted line fails, including a rewording of a step. Expected for the inbox reference: empty, or only line 3's mode names quoted differently.

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| L-D1 | Playbook diff above | Only the hunks listed | FAIL: `skills/dev/references/playbook-learn.md` does not exist ("missing copy"; the diff shows every line deleted) |
| L-D2 | Inbox diff above | Empty, or the line 3 mode-name hunk only | FAIL: `skills/dev/references/learn-inbox.md` does not exist |
| L-D3 | Headings unchanged: `grep -n '^#\{1,3\} ' skills/learn/SKILL.md` (13 headings) against the same on the playbook | Same 13 headings in the same order (Learn, Choose the mode, Steps 1–7, Note mode, Review mode, Example, Gotchas), none added | FAIL: file absent |
| L-D4 | `skills/learn/` untouched: `git diff --exit-code origin/main -- skills/learn`; `git status --short skills/learn` | Exit 0; no output | PASS (control): exit 0 at baseline; must stay 0 |
| L-D5 | Nothing else changed: `git diff --name-only origin/main` | Only `skills/dev/SKILL.md`, `skills/dev/references/playbook-learn.md`, `skills/dev/references/learn-inbox.md`, `README.md`, `AGENTS.md` (only the Merge policy's "stops at merge-ready, or earlier at its own terminal report" clause, L-P9) and `openspec/changes/feat-dev-learn-playbook/**` (after the archive move, `openspec/changes/archive/feat-dev-learn-playbook/**`); no `skills/learn/*`, `skills/dev/scripts/*`, `skills/dev/LICENSE.txt` (notice identical), `skills/cross-review/*`, `skills/github/*`, `REVIEW.md`, `.coderabbit.yaml` or `.github/*` | PASS (control): baseline lists only the change folder |

### Link resolution

```bash
# Every bundled file the new files name resolves inside skills/dev.
for f in skills/dev/references/playbook-learn.md skills/dev/references/learn-inbox.md; do
  grep -hoE '`(references|scripts|assets)/[^` ]+`' "$f" | tr -d '`' | sort -u \
    | while read -r p; do [ -e "skills/dev/$p" ] || echo "$f: missing $p"; done
done
# No pointer to the old reference name or the learn skill's folder remains.
grep -nE 'references/inbox\.md|`inbox\.md`|skills/learn|\.\./' \
  skills/dev/references/playbook-learn.md skills/dev/references/learn-inbox.md
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| L-L1 | First loop prints nothing | Every `references/...` named resolves in `skills/dev/` (`references/learn-inbox.md`) | FAIL: files absent |
| L-L2 | Second `grep` prints nothing | No `references/inbox.md`, bare `` `inbox.md` ``, `skills/learn` or `../` path in the new files | FAIL: files absent |
| L-L3 | `SKILL.md` route 2 names `references/playbook-learn.md`; `grep -n 'playbook-learn' skills/dev/SKILL.md` | At least one hit, in Routing | FAIL: no hit at baseline |

## Story 2: provenance is kept and the old skill is untouched

| ID | Command and check | Expected | Baseline result |
|---|---|---|---|
| V-1 | `sed -n '1,9p' skills/dev/SKILL.md` | `license:` names the adapted `learn` part (the learning loop, adapted from fx/skills) as well as the Scope Brief, head discipline and `team` playbook; still `see LICENSE.txt` | FAIL: baseline line names no `learn` part |
| V-2 | `metadata.upstream` | One quoted string of space-separated URLs containing `https://github.com/fx/skills/tree/4b1010d/skills/dev`, `https://github.com/fx/skills/tree/4b1010d/skills/team` and `https://github.com/fx/skills/tree/3de675e365e6eecbfbf7c89018e15a96d91859de/skills/learn` | FAIL: baseline lists the `dev` and `team` pins only |
| V-3 | `sed -n 's/^  upstream: "\(.*\)"$/\1/p' skills/dev/SKILL.md \| tr ' ' '\n' \| grep -vcE '^https://github.com/fx/skills/tree/[0-9a-f]{7,40}/skills/[a-z0-9-]+$'` | `0` (every token is a commit-pinned URL) | PASS (control): `0` at baseline; V-2 is unmet |
| V-4 | `diff skills/dev/LICENSE.txt skills/learn/LICENSE.txt; echo $?` | `0`, so `skills/dev/LICENSE.txt` needs no edit | PASS (control): `0` at baseline |
| V-5 | `agentskills validate skills/dev` | `Valid skill: skills/dev` | PASS (control) at baseline; must stay valid with the longer fields |
| V-6 | `scripts/check-descriptions.sh` | Exit 0; the description still opens with the explicit-use sentence | PASS (control): exit 0 at baseline |
| V-7 | `sed -n 's/^description: "\(.*\)"$/\1/p' skills/dev/SKILL.md \| wc -c` and its text | At most 1025, and the description mentions the `learn` playbook | FAIL on content: 525 at baseline, no `learn` playbook named |
| V-8 | `scripts/check-refs.sh` | Exit 0 | PASS (control): exit 0 at baseline |
| V-9 | `scripts/check-private.sh` | Exit 0 over every tracked file, this change folder included | PASS (control): exit 0 at baseline |
| V-10 | `for f in scripts/*.sh skills/*/scripts/*.sh; do bash -n "$f" \|\| exit 1; done`, then every `scripts/test-*.sh` and `skills/*/scripts/test-*.sh` | Exit 0, unchanged by this docs-only change | PASS (control): no syntax failure and no test failure at baseline |
| V-11 | `wc -l skills/dev/SKILL.md` | Under 500 | PASS (control): 98 at baseline |
| V-12 | `README.md` `dev` row | Lists the `learn` playbook with the others; the `learn` row stays (both entries exist during the overlap) | FAIL: baseline row lists eight playbooks, no `learn` |
| V-13 | New-side caller grep: `grep -rn 'learn' skills/dev scripts/ AGENTS.md README.md REVIEW.md .coderabbit.yaml` | Every hit is either the new playbook and its routing, the README `learn` row and license line (true while both entries exist), or unrelated wording (`scope-brief.md` line 8 "never learns") | PASS (control) at baseline: hits are README lines 27 and 45 and `scope-brief.md` line 8 only; recheck after |

## Private inbox untouched

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| P-1 | `learn-inbox.md`'s Location section after normalization is identical to `skills/learn/references/inbox.md` (L-D2), and still says "This skill never states a path" | No inbox location is written into the catalog | FAIL: file absent |
| P-2 | `git status --short --untracked-files=all \| grep -E '[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+\.md'` | No output: no lesson-record file was created in the worktree | PASS (control): no output at baseline |
| P-3 | Implementer and evaluator reports, and the coordinator's own commands for this change | Name no read, list or write under the inbox location; every inbox case was a paper replay. A report showing any such access fails the change, whatever its diff | NOT RUN: no implementation yet; check each report when it arrives |

## Reading rules for the reviewer

- A check passes only on a quoted instruction. For L-R1 to L-R13 and L-C1 to L-C5, record the exact line of `SKILL.md` (and of `playbook-learn.md`) that fixes the route, mode or write scope.
- Do not accept `check-refs.sh` exit 0 as proof that a prose pointer is right; follow each named file by eye (L-L1 to L-L3).
- Known-and-accepted, not failures: the `learn` procedure exists twice during the overlap (`skills/learn/` and the new playbook with `learn-inbox.md`); the global instructions still name the old skill's inbox reference and `/learn review` until the separate dotfiles PR; the copied text keeps its long sentences so the diff stays a reviewable copy; `skills/cross-review` and `skills/github` text naming `learn` stays, being true while both entries exist.
- Out of scope, so any hit is a scope breach (L-D5): edits to `skills/learn/`, `skills/dev/scripts/`, the dotfiles or global instructions; moves of `discovery`, `spec-writer`, `arch-review` or `cross-review`; any improvement to the copied procedure beyond the allowed hunks; a route renumbering.

### Self-correction owner replay (L-P11)

Run the example as `/dev learn`: its Step 3 selects `dev`'s `references/playbook-learn.md` as owner, so the edit targets the active playbook and leaves frozen `skills/learn/` untouched. Check the example and search all new-side references for another standalone self-owner.

### Explicit edit-worktree sync guard (L-R14)

For `/dev learn` explicitly selecting an existing change worktree, replay with `MERGE_HEAD` present and separately with an unfinished sync journal. Route 1 resolves only that selected change read-only, checks both guards and stops without writes or a TEAM line. With neither condition, route 2 selects learn. Merely running from a change worktree without selecting it for edits still follows L-R11/L-R12. No worktree is recreated to check.
