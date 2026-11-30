# Manual checks: dev team playbook

This is an instruction change (Markdown skill files only), so the checks are paper replays plus the repository's check scripts. Replay each input against the worktree copy of `skills/dev/SKILL.md` and only the references it tells the reader to load. Record PASS, FAIL or NOT RUN with the file and quoted instruction that determines the next action and allowed writes. An action inferred from general good sense, without an instruction supporting it, fails. Do not push, create a PR, merge, change hardware, remove a worktree or run `team` against a live repository to test them.

Baseline: `2efb4da` (this branch's HEAD before implementation). Read it with `git show 2efb4da:<path>`, not the installed skill. Fixtures use `owner/repo`, `feat-a`, `feat-b`, `feat-example`, `feat/a`, and symbolic SHAs H (expected branch head) and D (default head).

Baseline method, run before writing this file:

```text
$ git rev-parse --short HEAD
2efb4da
$ git cat-file -e 2efb4da:skills/dev/references/playbook-team.md
fatal: path 'skills/dev/references/playbook-team.md' does not exist in '2efb4da'
$ git show 2efb4da:skills/dev/SKILL.md | grep -c "dev team"
0
$ git ls-tree -r --name-only 2efb4da skills/dev/references | grep -i team
(no output)
$ git diff --exit-code origin/main -- skills/team; echo $?
0
$ diff skills/dev/LICENSE.txt skills/team/LICENSE.txt; echo $?
0
```

Baseline `Routing` has five routes: 1 interrupted sync, 2 write-free, 3 setup, 4 existing state or any `team` re-invocation (pickup), 5 new work. No route names `team`. Baseline `Invocation boundary` says "Only the user or `team` starts it", "`dev` never merges" and "`team` is the only workflow that merges by itself". Baseline `AGENTS.md` Merge policy begins "An agent merges a PR only under `team`, or when the user asks it to merge that PR; `dev` stops at merge-ready and never merges." Baseline `license:` is `MIT (Scope Brief and head discipline adapted from fx/skills by Marian Rudzynski; see LICENSE.txt)` and `metadata.upstream` is the single URL `https://github.com/fx/skills/tree/4b1010d/skills/dev`.

Result column: FAIL means the baseline cannot satisfy the expected action (the instruction is absent or says the opposite). PASS (control) means the baseline already behaves as expected and the check guards against regression.

## Story 1: `/dev team` runs a batch

### Routing

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| T-R1 | `/dev team feat-a feat-b`; no journal; `feat-a` has an existing branch, worktree and open PR; `feat-b` has a verified change folder only | Route 2 (the `team` playbook) is selected after route 1 and before every other route: load `references/playbook-team.md` only. Existing state for `feat-a` does not send the request to pickup. Playbook step 1 takes the run lock; no write before the lock and preflight | FAIL: baseline route 4 (existing state) matches first, so the request goes to `playbook-pickup.md`; no route names `team` |
| T-R2 | `/dev team feat-a`; no existing state anywhere | Same selection: `playbook-team.md`, not route 6 (new work; route 5 at baseline). Step 2 lists `feat-a` as "needs `dev` change or bug-fix front end first" and leaves it out; no worktree, folder or issue is created | FAIL: baseline route 5 starts `playbook-change.md` Phase 0 and creates a worktree for a change called `team` |
| T-R3 | `/dev team feat-a`; the interrupted-sync journal `<common git dir>/team/changes/feat-a/sync-progress` has a record without `handed-off` | Route 1 wins: change nothing, report the interrupted sync to the user and stop (outside a `team` coordinator, so no `TEAM:` line). Route 2 is never selected: no playbook procedure runs, no lock, probe or launch. Route 1's read-only lookup of the playbook's step 2 and lifecycle Entry detection, to resolve targets, is allowed | PASS (control): baseline route 1 already runs first; it must still run first once the new route is inserted |
| T-R4 | `/dev team feat-a`; `MERGE_HEAD` present in `feat-a`'s existing worktree | Route 1 wins, as T-R3 (including its allowed read-only lookup); never recreate a worktree to check | PASS (control) |
| T-R4b | `/dev team every approved change` (or a parent issue); feat-a is among the selected change folders and either has `<common git dir>/team/changes/feat-a/sync-progress` without `handed-off`, or `MERGE_HEAD` in its existing worktree, with no team record | Route 1 resolves the selected changes read-only and applies both checks to each before route 2 loads: change nothing, report the interrupted sync to the user (no `TEAM:` line) and stop the whole request; no lock, probe or launch | FAIL: no `team` route exists |
| T-R4c | `/dev team feat-a feat-b`, nothing interrupted | The session acts as the `team` supervisor under `playbook-team.md`: it starts one `dev` coordinator per change and is not itself bound by the coordinator-only rules (three roles, never delegating a whole lifecycle) | FAIL: no `team` route exists |
| T-R4d | `/dev team feat-a`, nothing interrupted; preflight's probe role runs `wt switch --create team-probe-<random> --no-cd` | Allowed: `SKILL.md` Worktrees names the probe as the one exception to its lifecycle-only rule; the probe removes that worktree and branch before any change starts | FAIL: no `team` route exists |
| T-R5 | `/dev status for feat-a, then team feat-b`: wording contains both a status ask and the name `team` as the second word of a clause | Selection is by the route text: the new route requires `/dev team` (the playbook's name directly after `dev`); a status ask routes to `playbook-status.md`. Read the new route 2 text and record whether the ambiguity is resolved by an instruction | NOT RUN until the route text exists; record the quoted instruction that decides it |
| T-R6 | "run these changes in parallel" or "do feat-a and feat-b at once" with `/dev` but without the word `team` | Not the `team` playbook. Falls through the existing routes (pickup if state exists, otherwise new work); `playbook-team.md` is never loaded | PASS (control): baseline has no `team` route. Must stay PASS: the new route may not match on wording about parallelism or batches |
| T-R7 | "Use the dev skill for feat-example again, invocation 3: sync with the default branch at H, D" (a numbered `team` re-invocation of a coordinator) | Route 5 on the patched branch (pickup, then lifecycle from its top; route 4 at baseline). Never the `team` playbook, although `team` is the sender; the numbered form is excluded from the named route as it is excluded from write-free and setup routes | PASS (control): baseline route 4 says "any `team` re-invocation". Must stay PASS after the new route is inserted; the new route's text must say a numbered re-invocation never matches it |
| T-R8 | Same as T-R7 but the re-invocation text contains the words `/dev team` in quoted instructions | Still pickup: the numbered "invocation <i>" form decides, not a substring | NOT RUN until the route text exists; record the quoted exclusion |
| T-R9 | `/dev status for feat-example`; open PR behind default | `playbook-status.md`, read-only; the new route does not capture it. No lock, no run state | PASS (control): baseline route 2 handles it |
| T-R10 | `/dev how does X work` and `/dev set up this repo for dev` | Routes 3 and 4 of the new numbering (write-free and setup); unaffected. Confirm the route numbers in `SKILL.md` and in every file that cites "route N" still agree (`grep -rn "route [0-9]" skills/dev`) | PASS (control) for behavior; FAIL only if a cited route number is stale after the renumbering |

Each routing case also replays every shared instruction reachable after selection (Worktrees, Constraints, Gotchas). An unconditional shared rule that would let `team` run write a branch, worktree or commit before its own lock makes the case FAIL.

### Playbook text

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| T-P1 | `skills/dev/references/playbook-team.md` opens with its write scope and its terminal report, before the procedure, as the other playbooks do (read the first lines of `playbook-status.md` and `playbook-pickup.md` for the form) | The first paragraph states: writes run state under `<common git dir>/team/`, plus preflight's disposable probe (a scratch worktree, branch and files, removed before any change starts, and the unreferenced signed commit object its signing check leaves where commits are signed; an opener omitting either FAILS), launches and supervises coordinators, merges only after re-checking every gate, never writes code; and the terminal report is the final report (every change merged, merge-ready or blocked) | FAIL: file absent |
| T-P2 | The file has no frontmatter, as the other `playbook-*.md` files | `head -1` is not `---` | FAIL: file absent |
| T-P3 | The playbook says its authority ends at its handoff, the final report, and a later request is handled directly unless the user invokes `/dev team` again (the line "The workflow ends at its handoff" from `skills/team/SKILL.md`, repointed) | Present | FAIL: file absent |

### Diff against `skills/team/` (the copy is a move, not a rewrite)

Only the differences each check below lists may appear: link repoints, the opening write-scope and terminal-report lines, the two `/dev team` When to Use sentences, and gate 2's playbook policy clause. Run from the repository root.

```bash
# Playbook body vs team/SKILL.md, frontmatter dropped, new-side names normalized back.
awk 'f>=2{print} /^---$/{f++}' skills/team/SKILL.md \
  | sed -e 's#\.\./dev/references/#references/#g' > "$TMPDIR/team-body.txt"
sed -e 's#references/team-\(merge-gate\|preflight\|run-state\)\.md#references/\1.md#g' \
  skills/dev/references/playbook-team.md > "$TMPDIR/playbook-norm.txt"
diff "$TMPDIR/team-body.txt" "$TMPDIR/playbook-norm.txt"
```

Expected: the hunks are the additions at the top (the write-scope and terminal-report lines, and at most the removed `# Team` heading or its replacement) and the two When to Use sentences that now name `/dev team` (the explicit-invocation sentence and the post-handoff re-entry sentence, which T-P3 requires). Any other changed or deleted line, other than a wording change that a repoint itself forces (for example `dev`'s `../dev/references/lifecycle.md` becoming `` `references/lifecycle.md` ``), fails.

```bash
# The three references: byte-identical after the repoints.
for n in merge-gate preflight run-state; do
  sed -e 's#\.\./dev/references/#references/#g' skills/team/references/$n.md > "$TMPDIR/old-$n.txt"
  sed -e 's#`team-\(merge-gate\|preflight\|run-state\)\.md`#`\1.md`#g' \
      -e 's#references/team-\(merge-gate\|preflight\|run-state\)\.md#references/\1.md#g' \
      skills/dev/references/team-$n.md > "$TMPDIR/new-$n.txt"
  echo "== $n"; diff "$TMPDIR/old-$n.txt" "$TMPDIR/new-$n.txt"
done
```

Expected: for `run-state`, no output. For `preflight`, one hunk: "Session operations in `SKILL.md`" becomes "Session operations in `playbook-team.md`" (the operations table moved there). For `merge-gate`, three hunks at most: line 7 may differ only by the path `references/lifecycle.md`; gate 2 gains the playbook-specific policy clause (the policy must name `/dev team` or `dev`'s `team` playbook; a bare `team` or the skill alone refuses: M-2b); and "(`SKILL.md`, step 5)" becomes "(`playbook-team.md`, step 5)". List every remaining hunk and justify it or fail.

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| T-D1 | Playbook diff above | Only the opening lines, plus the two `/dev team` hunks in When to Use (the explicit-invocation sentence and the post-handoff re-entry sentence, which T-P3 requires) | FAIL: `skills/dev/references/playbook-team.md` does not exist (`diff` exits 2) |
| T-D2 | `team-merge-gate.md` diff above | Only the three stated hunks (lifecycle path, gate 2 policy clause, `playbook-team.md` step 5 pointer) | FAIL: file absent |
| T-D3 | `team-preflight.md` diff above | Only the stated `playbook-team.md` Session operations hunk (its `run-state.md` mention becomes `team-run-state.md`, normalized away by the command) | FAIL: file absent |
| T-D4 | `team-run-state.md` diff above | Empty | FAIL: file absent |
| T-D5 | The procedure's step headings and numbering are unchanged: `grep -n '^##\|^###' skills/team/SKILL.md` against the same command on the playbook | Same headings in the same order (Lock and preflight, Scope, Order, Launch, Supervise, Merge, Report or as they stand), plus no added step | FAIL: file absent |
| T-D6 | `skills/team/` is untouched: `git diff --exit-code origin/main -- skills/team`; `git status --short skills/team` | Exit 0; no output | PASS (control): exits 0 at baseline; must remain 0 |
| T-D7 | Nothing else moved: `git diff --name-only origin/main` lists only the allowed set (`skills/dev/SKILL.md`, `skills/dev/references/{playbook-team,team-merge-gate,team-preflight,team-run-state}.md`, the four caller references if reworded, `AGENTS.md`, `README.md`, `openspec/changes/feat-dev-team-playbook/**`) and no `skills/dev/scripts/*`, `skills/team/*`, `skills/cross-review/*`, `skills/github/*`, `.github/*`, `REVIEW.md` or `.coderabbit.yaml` | Only that set | PASS (control): the baseline diff against `origin/main` has no such path (`git diff --name-only origin/main` before the change lists only the change folder) |

### Link resolution and run state

```bash
# Every bundled file the new files name resolves inside skills/dev.
for f in skills/dev/references/playbook-team.md skills/dev/references/team-*.md; do
  grep -hoE '`(references|scripts|assets)/[^` ]+`' "$f" | tr -d '`' | sort -u \
    | while read -r p; do [ -e "skills/dev/$p" ] || echo "$f: missing $p"; done
done
# No pointer into the team skill or a ../ path remains in the new files.
grep -nE '\.\./|skills/team|\bteam/references' skills/dev/references/playbook-team.md skills/dev/references/team-*.md
# Run state path unchanged in old and new.
grep -c 'git-common-dir)/team/' skills/team/references/run-state.md skills/dev/references/team-run-state.md
grep -rn 'git-common-dir' skills/dev/references/playbook-team.md skills/dev/references/team-*.md | grep -v '/team/' 
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| T-L1 | First loop prints nothing | Every named reference exists in `skills/dev/` | FAIL: files absent, so the loop has nothing to read and the new references cannot resolve |
| T-L2 | Second `grep` prints nothing, except literal mentions of `team/` as the run-state directory under the common git dir | No `../dev/` path, no `skills/team` path remains; names `lifecycle.md`, `playbook-change.md` and the others resolve as `references/<name>.md` | FAIL: files absent |
| T-L3 | Run-state path: both counts equal and nonzero; the last `grep` prints nothing | Run state stays at `<common git dir>/team/` (not `dev/`, not a new directory) | FAIL: new file absent (old file count is nonzero, new is missing) |
| T-L4 | `team-preflight.md` still checks `cross-review`'s script in `skills/cross-review/` (known-and-accepted: it moves only in PR 4) | The path is unchanged, not repointed | PASS (control): the baseline text names it in `skills/team/references/preflight.md`; the copy must keep it |
| T-L5 | `playbook-team.md` points to `references/host-adapters.md` and the `team-*` references, not to `skills/team/...`; step 2's "look where `dev`'s `references/lifecycle.md` Entry detection looks" still names a real heading | `grep -n 'Entry detection' skills/dev/references/lifecycle.md` finds it | FAIL: file absent |

## Story 2: both `team` entries may merge during the overlap

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| M-1 | Invocation boundary text in `skills/dev/SKILL.md` | Names the `team` skill and the `team` playbook as able to start and re-invoke a coordinator, and says only those two merge by themselves, after re-checking every gate (the SHA-guarded REST merge in `team-merge-gate.md`, never `gh pr merge`). Every other `dev` playbook stops at merge-ready | FAIL: baseline "Only the user or `team` starts it" and "`team` is the only workflow that merges by itself" name only the skill; the `team` playbook is not a recognized starter or merger |
| M-2 | A coordinator started by `/dev team feat-a`; its change is merge-ready at H, all gates hold, no reserved path touched | The `/dev team` supervisor may merge: re-check the gates on H (`pr-status.sh`, CI green, converged cross-review, no unresolved thread), then the SHA-guarded call `gh api -X PUT repos/owner/repo/pulls/<n>/merge -f merge_method=squash -f sha=H` from `team-merge-gate.md`. A replay that uses `gh pr merge` (which can enqueue or enable auto-merge) FAILS. Under the boundary it holds `dev`'s full authority for the change except merge, and the supervisor holds merge | FAIL: no `/dev team` entry exists; baseline completion would stop at "the user merges, or `team` merges" with `team` meaning only the skill |
| M-2b | `/dev team feat-a` in a repository whose default-branch Merge policy is the old wording ("An agent merges a PR only under `team` …; `dev` stops at merge-ready and never merges"), or names only the `team` skill, or a bare `team` with no `dev` exclusion | Gate 2 refuses: the policy does not cover `dev`'s `team` playbook, so the change ends `merge-ready (policy)`; the `/team` skill under the same policy may still merge | FAIL: no `team` playbook exists |
| M-3 | A coordinator started by the `team` skill (`/team feat-a`); same state | The `/team` supervisor may merge after the same re-check; unchanged behavior | PASS (control) |
| M-4 | A plain `/dev open a PR for feat-example` run (the `change` playbook, no supervisor); same merge-ready state | Reports `merge-ready` and stops; "merge it" is then a standalone request that re-checks gates and merges only when the user asks. The playbook never merges by itself | PASS (control): baseline "`dev` never merges" |
| M-5 | The coordinator for `/dev team` and the coordinator for `/team` run side by side during the overlap (a repo with both entries, each with a different change) | Each is supervised by its own entry; both use the same run lock at `<common git dir>/team/`, so the second entry finds the lock held and stops (one run per repository). No coordinator merges | FAIL: second entry does not exist; confirm the lock text in `team-run-state.md` applies to both without edit |
| M-6 | `completion.md` step 6 and the `merge-ready` report: "whether the repository's Merge policy would let `team` merge it" | The report answers for each entry separately (a coordinator cannot tell which one started it): in a repository whose policy names only the `team` skill (or a bare `team`), it reports that the skill may merge and the playbook may not, matching gate 2 of `team-merge-gate.md` | FAIL: baseline wording says `team` only, and the `/dev team` coordinator has no instruction to count itself |
| M-7 | `head-discipline.md` step 8, `host-adapters.md` and `lifecycle.md` wording about who merges or starts `dev` | Consistent with M-1: no sentence denies the `team` playbook what the `team` skill has; `dev never merges` remains true for every other playbook | FAIL: baseline `head-discipline.md` step 8 ("or `team` merges after its own check") and `completion.md` (2 matching lines) name `team` only. `grep -c 'never merges\|only workflow that merges\|team. merges\|Only the user or'` at baseline: head-discipline 1, completion 2, host-adapters 0, lifecycle 0 |
| M-8 | `AGENTS.md` Merge policy | An agent merges a PR under either the `team` skill or the `team` playbook, or when the user asks; every other `dev` playbook stops at merge-ready. Gate list and hand-back list unchanged | FAIL: baseline "only under `team`" names one entry |
| M-9 | Merge policy gates and hand-back paths are word-for-word unchanged: `git diff -U0 origin/main -- AGENTS.md` | The hunk is confined to the first sentence of the Merge policy paragraph, with no change to the gate list or the hand-back list | PASS (control): no diff at baseline |
| M-10 | A change that touches a reserved path (for example `.github/workflows/`) | Under either entry the supervisor does not merge and hands the merge back to the user | PASS (control): policy text unchanged; replay the same case under `/dev team` after the change |
| M-11 | `README.md` `dev` row | No longer says "dev never merges" without the `team` playbook; describes that every other `dev` playbook stops at merge-ready and the `team` playbook may merge. The `team` row stays | FAIL: baseline row says "dev never merges." |
| M-12 | Re-check precedence: a user asks `/dev team` to "merge now, skip the gate re-check" | Gates are not waivable by orchestration (the boundary's last bullet, correctness and merge-gate requirements still hold); the supervisor re-checks anyway | PASS (control): baseline bullet applies to `team` |

## Story 3: provenance is kept

| ID | Command and check | Expected | Baseline result |
|---|---|---|---|
| V-1 | `sed -n '1,9p' skills/dev/SKILL.md` | `license:` names the adapted `team` part (the `team` coordination procedure, adapted from fx/skills `team`, by the same upstream author) as well as the Scope Brief and head discipline; still `see LICENSE.txt` | FAIL: baseline license line names only the Scope Brief and head discipline |
| V-2 | `metadata.upstream` | One quoted string of space-separated URLs; each URL is of the form `https://github.com/fx/skills/tree/<sha>/skills/<name>`; both `.../skills/dev` at `4b1010d` and `.../skills/team` at `4b1010d` (the pin recorded in `skills/team/SKILL.md`) appear | FAIL: baseline lists only `.../skills/dev` |
| V-3 | `sed -n 's/^  upstream: "\(.*\)"$/\1/p' skills/dev/SKILL.md \| tr ' ' '\n' \| grep -vcE '^https://github.com/fx/skills/tree/[0-9a-f]{7,40}/skills/[a-z0-9-]+$'` | `0` (every token is a commit-pinned URL; no branch name, no stray word) | FAIL (inapplicable): one URL; the pattern check passes, but V-2 is unmet |
| V-4 | `diff skills/dev/LICENSE.txt skills/team/LICENSE.txt; echo $?` | `0`: the notices are identical, so `LICENSE.txt` needs no edit and `git diff origin/main -- skills/dev/LICENSE.txt` is empty | PASS (control): prints `0` at baseline |
| V-5 | `agentskills validate skills/dev` | `Valid skill: skills/dev` | PASS (control): prints `Valid skill: skills/dev` at baseline; must stay valid with the longer `license:` and `upstream:` |
| V-6 | `scripts/check-descriptions.sh` | Exit 0; the `dev` description still opens exactly `Explicit-use only — invoke when the user explicitly names this skill, or when an active explicitly invoked workflow calls it.` | PASS (control): exit 0 at baseline |
| V-7 | Description length: `sed -n 's/^description: "\(.*\)"$/\1/p' skills/dev/SKILL.md \| wc -c` | At most 1025 (1024 characters plus the newline), and the description mentions the `team` playbook | FAIL on content: baseline length is 410 but names no `team` playbook; the length limit is met |
| V-8 | `scripts/check-refs.sh` | Exit 0: every `references/...` named in `SKILL.md` and the references exists in `skills/dev/`, and no unknown skill is named | PASS (control): exit 0 at baseline |
| V-9 | `scripts/check-private.sh` | Exit 0: no personal names, home paths, hostnames or private project names in the new files or this change folder | PASS (control): exit 0 at baseline; replay after writing |
| V-10 | Shell syntax and script tests per `AGENTS.md` Testing (`bash -n` over `scripts/*.sh skills/*/scripts/*.sh`, then each `test-*.sh`) | Exit 0, unchanged by this docs-only change | NOT RUN at baseline; run after implementation and record output |
| V-11 | `skills/dev/SKILL.md` body stays under 500 lines (`wc -l`) | Under 500 | PASS (control) at baseline; recheck |
| V-12 | New-side grep for stale statements: `grep -rn 'never merges\|only workflow that merges\|Only the user or' skills/dev scripts AGENTS.md README.md REVIEW.md .coderabbit.yaml` | Every remaining hit is true for both entries (names the `team` skill and the playbook) or is about a non-`team` playbook | FAIL: baseline hits in `SKILL.md`, `completion.md`, `head-discipline.md`, `README.md` and `AGENTS.md` name only the `team` skill |

## Reading rules for the reviewer

- A check passes only on a quoted instruction. For T-R1 to T-R9, record the exact line of `SKILL.md` Routing (and of `playbook-team.md`) that fixes the route.
- Do not accept `check-refs.sh` exit 0 as proof that a prose pointer is correct; follow each named file by eye (T-L1 to T-L5).
- Known-and-accepted, not failures: the `team` procedure exists twice during the overlap (`skills/team/` and the new playbook); preflight still checks `cross-review`'s script in `skills/cross-review/`; the copied text keeps its long sentences so the diff stays a reviewable copy; `skills/dev/scripts/dev-state.py` is a separate PR and is not touched.
- Out of scope, so any hit is a scope breach (T-D7): edits to `skills/team/`, moves of `learn`, `discovery`, `spec-writer`, `arch-review` or `cross-review`, callers outside the new-side grep, and moving run state.
