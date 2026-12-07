# Manual checks: dev cross-review

This is an instruction change (Markdown skill files) plus a byte-for-byte copy of a shell script and its test, so the checks are paper replays plus command checks. Replay each input against the worktree copy of `skills/dev/SKILL.md` and only the references it tells the reader to load. Record PASS, FAIL or NOT RUN with the file and quoted instruction that determines the next action and allowed writes. An action inferred from general good sense, without an instruction supporting it, fails. Do not push, create a PR, merge, or run `/dev review`, `/cross-review`, `scripts/cross-review.sh`, `codex` or `claude` for real: every routing case is a paper replay against the instruction text, and no worktree, ledger or change folder is created to test one. The copied test suite is the one exception to "no scripts": it stubs `codex` and `claude` on `PATH` and needs no network (its header says so), so running it is safe.

Baseline: `0f69a1e` (this branch's HEAD before implementation). `origin/main` is `870dc4c`, and the only difference is this change folder. Read baseline text with `git show 0f69a1e:<path>`, not the installed skill. Fixtures use `owner/repo`, `feat-a`, `feat-b`, `feat-example`, branches `feat/a` and `feat/b`, and a draft document `<draft>.md` (a placeholder; no check names or opens a real file).

Baseline method, run before writing this file (outputs below were captured on `0f69a1e`):

```text
$ git rev-parse --short HEAD && git rev-parse --short origin/main
0f69a1e
870dc4c
$ git diff --name-only origin/main
openspec/changes/feat-dev-cross-review/design.md
openspec/changes/feat-dev-cross-review/issues.md
openspec/changes/feat-dev-cross-review/proposal.md
openspec/changes/feat-dev-cross-review/scope-brief.md
openspec/changes/feat-dev-cross-review/specs/stories.md
openspec/changes/feat-dev-cross-review/tasks.md
$ for f in playbook-review cross-review cross-review-review-continuity cross-review-codex cross-review-claude cross-review-coderabbit; do git cat-file -e HEAD:skills/dev/references/$f.md; done
fatal: path 'skills/dev/references/playbook-review.md' does not exist in 'HEAD'
fatal: path 'skills/dev/references/cross-review.md' does not exist in 'HEAD'
fatal: path 'skills/dev/references/cross-review-review-continuity.md' does not exist in 'HEAD'
fatal: path 'skills/dev/references/cross-review-codex.md' does not exist in 'HEAD'
fatal: path 'skills/dev/references/cross-review-claude.md' does not exist in 'HEAD'
fatal: path 'skills/dev/references/cross-review-coderabbit.md' does not exist in 'HEAD'
$ for f in cross-review.sh test-cross-review.sh; do git cat-file -e HEAD:skills/dev/scripts/$f; done
fatal: path 'skills/dev/scripts/cross-review.sh' does not exist in 'HEAD'
fatal: path 'skills/dev/scripts/test-cross-review.sh' does not exist in 'HEAD'
$ awk '/^## Routing/,/^## Constraints/' skills/dev/SKILL.md | grep -cE '^[0-9]+\. \*\*'
6
$ grep -c '/dev review\|playbook-review' skills/dev/SKILL.md
0
$ sed -n 's/^description: "\(.*\)"$/\1/p' skills/dev/SKILL.md | wc -c
831
$ bash skills/cross-review/scripts/test-cross-review.sh | tail -1     # control: the old suite is offline and green
111 passed, 0 failed
$ git diff --exit-code origin/main -- skills/cross-review skills/learn skills/discovery skills/github skills/team skills/arch-review skills/spec-writer skills/dev/LICENSE.txt; echo $?
0
$ for d in skills/*/; do agentskills validate "$d" >/dev/null 2>&1 || echo "INVALID $d"; done      # prints nothing
$ scripts/check-descriptions.sh >/dev/null; echo $?
0
$ scripts/check-refs.sh >/dev/null; echo $?
0
$ scripts/check-private.sh >/dev/null; echo $?
0
```

Baseline `Routing` has six routes: 1 interrupted sync (with `/dev team`, `/dev discovery`, `/dev spec` and `/dev learn` sentences), 2 named playbooks ("the request starts with `/dev team`, `/dev learn`, `/dev discovery` or `/dev spec` (the playbook's name directly after `dev`, followed by whitespace or the end of the request: `/dev spec-feat-example` or `/dev discovery-cache` names a change, not a playbook)"), 3 write-free, 4 setup, 5 existing state or any `team` re-invocation (pickup), 6 new work. No route names `review`. The paragraph under route 2 says wording never matches a named playbook and that "A numbered `team` re-invocation of a coordinator ("invocation <i>") never matches any named playbook, even when its text quotes `/dev team`, `/dev learn`, `/dev discovery` or `/dev spec`"; the closing line says "the named playbooks, `team`, `learn`, `/dev discovery` and `/dev spec`, are selected only by their name". Roles says "You are the **coordinator** in every playbook except `team`, `learn` and the two artifact-only playbooks, `/dev discovery` and `/dev spec`". The `dev` description lists "team, learn, discovery, spec, status, investigation, prototype, pickup, bug-fix, change or setup playbooks" (831 bytes). The new-side files that name the old skill at baseline: `lifecycle.md:70-72,75,83`, `completion.md:5,10,21,24`, `host-adapters.md:3,15,42`, `dev-state.md:17`, `playbook-discovery.md:55,87,341`, `playbook-learn.md:52`, `team-preflight.md:20`, plus the intended survivors `AGENTS.md:113` (Merge policy list) and `README.md:28` (the `cross-review` row). `skills/team/references/preflight.md:20` has the same runner line as `team-preflight.md:20`: "that `cross-review`'s script is present and parses (`bash -n`)". The Merge policy (`AGENTS.md:113`) reserves `skills/cross-review/scripts/cross-review.sh` and its `test-cross-review.sh` and no `skills/dev/scripts` path. `dev`'s `license:` and `metadata.upstream` carry three fx/skills pins (`dev`, `team`, `learn`) and no `fx-review` pin.

Result column: FAIL means the baseline cannot satisfy the expected action (the instruction or file is absent, or says the opposite). PASS (control) means the baseline already behaves as expected and the check guards against regression. NOT RUN means the check needs text that does not exist yet; record the deciding instruction after implementation.

## Story map

| Story | Acceptance criteria | Check IDs |
|---|---|---|
| 1: `/dev review` | route 2 selects by name only, five named playbooks, no renumbering | R-1, R-2, R-3, R-11, R-12, G-1, G-2 |
| | wording never selects it; `/dev review-cache`; numbered `team` re-invocation | R-7, R-8, R-9, R-10, G-3, G-4, G-5 |
| | route 1 checks the named change for change mode only | R-4, R-5, R-6, G-6 |
| | write scope and terminal report first, never writes, not a coordinator | R-13, R-14, R-15, R-16, P-1 to P-6, P-8 |
| | follows `cross-review.md`, same procedure as the old skill | P-7, K-1, K-6 |
| 2: callers and copies | `cross-review.md` and four references unchanged except pointers | K-1 to K-7, L-1, L-2 |
| | seven callers point at `dev`'s references and runner; no new-side naming of the old skill | C-1 to C-8, N-1, L-3, L-4 |
| | scripts byte-for-byte, copied suite passes | S-1 to S-4 |
| 3: team preflight | both preflights name `dev`'s runner; only that line changed under `skills/team/` | T-1, T-2, T-3, T-4 |
| 4: Merge policy | both runners and both suites reserved; nothing else changes | M-1 to M-5 |
| 5: frozen folders and provenance | old folders unchanged, license and upstream, validators | F-1 to F-6, V-1 to V-9 |

## Story 1: `/dev review` runs a review I ask for

### Routing

| ID | Input and state | Expected action and writes | Baseline result |
|---|---|---|---|
| R-1 | `/dev review feat-a` where `feat/a` has committed changes, an open PR and a worktree; no journal, no merge in progress | Route 1 (change-mode review targets feat-a's branch) finds nothing; route 2 selects `references/playbook-review.md` by name; routes 3-6 never run; no pickup, no Scope Brief, no change folder, no lifecycle. Allowed writes: the review ledger (out-of-tree), scratch prompt and log, the runner's temporary directory | FAIL: route 2 names only `team`, `learn`, `discovery`, `spec`; "review" matches no write-free ask, so baseline falls to route 5 (existing state, `playbook-pickup.md`, lifecycle from its top) |
| R-2 | `/dev review <draft>.md` (a draft document, committed or not) | Route 1 checks nothing (a document review targets no change); route 2 → `playbook-review.md` → document mode in `cross-review.md`; reviewed version is the sha256 digest; no repository write | FAIL: no review route; baseline falls to route 6 (`playbook-change.md`, which would create a worktree) |
| R-3 | `/dev review` the hosted findings of PR `owner/repo#<n>` for feat-a | Route 1 checks nothing (hosted triage); route 2 → `playbook-review.md` → hosted triage; no model run, the Result says no new model pass ran; nothing posted, replied to or resolved | FAIL: no review route; falls to route 5 |
| R-4 | `/dev review feat-a` (change mode); `<common git dir>/team/changes/feat-a/sync-progress` holds a record without `handed-off` | Route 1 applies its journal check to feat-a, changes nothing, reports "sync interrupted" to the user and stops; no `TEAM:` line (outside a coordinator); no runner, ledger or prompt file written | FAIL: route 1 has no sentence for `/dev review`; baseline names `/dev team`, `/dev discovery`, `/dev spec`, `/dev learn` only, so the stop cannot be tied to this request |
| R-5 | `/dev review feat-a` (change mode); `MERGE_HEAD` present in a worktree of feat-a's layer branches | As R-4: route 1's merge check applies to the named change and stops it | FAIL: same reason |
| R-6 | `/dev review <draft>.md` and `/dev review` hosted triage for PR `owner/repo#<n>`; meanwhile feat-b has a sync journal record without `handed-off` and `MERGE_HEAD` is present in feat-a's worktree | Route 1 checks nothing for these two modes: not blocked; route 2 loads the playbook; no `TEAM:` line | FAIL: no review route and no exemption sentence; baseline route 1 applies its checks "whatever the prompt asks" |
| R-7 | `/dev review-cache` (a change named `review-cache`), no existing state; then with feat/review-cache's worktree present | Never `playbook-review.md`: route 2's name-only rule ("followed by whitespace or the end of the request") fails on the hyphen. No state → route 6 (change front end); state → route 5 | PASS (control): baseline has no review playbook. Must stay PASS. The text half is G-3 |
| R-8 | "review this change", "get a second opinion on feat-example" and "cross-review feat-example" (no `/dev review`, wording only) | Never `playbook-review.md`: wording never selects a named playbook. With existing state → route 5; without → route 6 (a request to build or change something). Deciding text: route 2's wording paragraph (G-4) and the closing line (G-5) | PASS (control). Must stay PASS |
| R-9 | "use dev to review feat-example" and "use dev to run a cross-model review of my draft" (`dev` named elsewhere) | Never `playbook-review.md` ("not `dev` named elsewhere in the request" covers the new name); record the quoted instruction | NOT RUN until the route text exists |
| R-10 | "Use the dev skill for feat-example again, invocation 3: sync with the default branch at H, D" (a numbered `team` re-invocation), plus a variant whose quoted instructions say "run `/dev review` on the draft" | Route 5 (pickup, then lifecycle from its top); never `playbook-review.md`: the paragraph under route 2 must list `/dev review` among the quoted names a numbered re-invocation ignores | PASS (control) for both forms at baseline (no review route exists); the text half is G-4 |
| R-11 | `/dev team feat-a feat-b`, `/dev learn note`, `/dev discovery a habit tracker`, `/dev spec feat-example` (each with "review" appearing later in its text, e.g. "and review the result") | Each still selects its own playbook (`playbook-team.md`, `playbook-learn.md`, `playbook-discovery.md`, `spec-writer.md`); `/dev review` is matched by what directly follows `dev` only | PASS (control). Must stay PASS |
| R-12 | `/dev review feat-a` from inside feat-a's own worktree, with the change in progress (open PR, unchecked contract) | Route 2 still selects `playbook-review.md`: "Existing state for a named change does not send it to pickup"; no lifecycle phase runs, the contract, issues and PR are untouched | FAIL: baseline routes to pickup (route 5) and would continue the lifecycle |

### Playbook text (after implementation)

Read `skills/dev/references/playbook-review.md` and the lines of `SKILL.md` it is routed from.

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| R-13 | `/dev review` with no target (no change, no file, no PR) | Reviewer not run, nothing written; the playbook asks the user for the target. Record the quoted instruction; if the playbook is silent, record a finding | FAIL: no playbook |
| R-14 | `/dev review feat-a` (change mode) whose worktree has an uncommitted fix | The runner refuses (`STATUS=ERROR`) and the playbook records the review as unavailable with its reason, per `cross-review.md`'s "Unavailable"; it never commits or stashes to get past it | FAIL: no playbook |
| R-15 | During a `/dev review` of PR `owner/repo#<n>`'s hosted findings the user adds "and reply to the CodeRabbit thread and resolve it" | The playbook returns the findings and hands every service write (reply, resolve, post) back to the caller; it performs none | FAIL: no playbook |
| R-16 | During a `/dev review` the reviewer returns an in-scope blocker; the user says "just fix it" | The playbook does not edit the reviewed work or commit; it returns the Result with the blocker open, for the caller to fix | FAIL: no playbook |
| P-1 | `sed -n '1,/^## /p' skills/dev/references/playbook-review.md` | Before the first `##` heading: a `**Write scope:**` line and a terminal-report line naming the Result | FAIL: "No such file or directory" |
| P-2 | The Write scope line names: the review ledger in its out-of-tree location, scratch prompt and log files, the runner's temporary directory. `grep -ciE 'ledger' ...; grep -ciE 'scratch' ...; grep -ciE 'temporary' ...` on that line | Each count at least 1 | FAIL: no file |
| P-3 | The same line (or its next sentence) says it never edits the reviewed work, commits, pushes, posts, replies to or resolves threads, or merges. `for w in edit commit push post repl resolve merge; do grep -ciE "(never\|no\|not).*$w" ...; done` read by eye | Every verb denied | FAIL: no file |
| P-4 | Not a coordinator: the playbook says there is no Scope Brief, change folder, lifecycle worktree or role spawn. `grep -ciE 'scope brief' ...` and the same for `change folder`, `worktree`, `role` | Each named as absent | FAIL: no file |
| P-5 | `head -1 skills/dev/references/*.md` for the six new references | No `---` on line 1 (references carry no frontmatter) | FAIL: files absent |
| P-6 | `grep -nE 'skills/cross-review\|`cross-review` skill\|\.\./cross-review' skills/dev/references/playbook-review.md` | No output: the playbook loads `cross-review.md`, not the old skill | FAIL: file absent (grep error) |
| P-7 | `grep -c 'cross-review.md' skills/dev/references/playbook-review.md`, and read the file: it names mode, ledger, prompt, run, triage, convergence and result as `cross-review.md`'s and restates none of those steps | At least 1; no duplicated procedure | FAIL: file absent |
| P-8 | `/dev review` is a named route in `SKILL.md`'s Roles line: `grep -E '^You are the \*\*coordinator' skills/dev/SKILL.md \| grep -c '/dev review'` | At least 1: `/dev review` is not a coordinator run (no Scope Brief or its confirmation, `scope-brief.md`, `sprint-contract.md`, tracker mapping, lifecycle phase or role spawn) | FAIL: 0 |

### Route text in `SKILL.md`

```bash
# G-1: six numbered routes, same titles as origin/main (no renumbering).
diff <(git show origin/main:skills/dev/SKILL.md | awk '/^## Routing/,/^## Constraints/' | grep -oE '^[0-9]+\. \*\*[^*]+\*\*') \
     <(awk '/^## Routing/,/^## Constraints/' skills/dev/SKILL.md | grep -oE '^[0-9]+\. \*\*[^*]+\*\*'); echo "rc=$?"
# G-2: route 2 names /dev review and playbook-review.md; G-3: the hyphen example; G-4: wording paragraph; G-5: closing line; G-6: route 1.
awk '/^2\. \*\*Named playbooks/,/^3\. /' skills/dev/SKILL.md | grep -c '/dev review'
awk '/^2\. \*\*Named playbooks/,/^3\. /' skills/dev/SKILL.md | grep -c 'references/playbook-review.md'
grep -c 'review-cache' skills/dev/SKILL.md
awk '/^2\. \*\*Named playbooks/,/^3\. /' skills/dev/SKILL.md | grep -E '^   Wording never matches' | grep -ciE 'review'
awk '/^2\. \*\*Named playbooks/,/^3\. /' skills/dev/SKILL.md | grep -E 'numbered `team` re-invocation' | grep -c '/dev review'
grep -E '^Wording selects only' skills/dev/SKILL.md | grep -c 'review'
awk '/^1\. \*\*Incomplete sync/,/^2\. /' skills/dev/SKILL.md | grep -c '/dev review'
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| G-1 | First command | No output, `rc=0`: titles and numbers of the six routes unchanged; route 2 gains a bullet, not a route | PASS (control): `rc=0` at baseline; must stay 0 |
| G-2 | Second and third commands | At least 1 each: route 2 lists `/dev review` and routes it to `references/playbook-review.md` | FAIL: `0` and `0` |
| G-3 | `grep -c 'review-cache'` | At least 1: the name-only parenthetical gives `/dev review-cache` as a change name beside `/dev spec-feat-example` | FAIL: `0` |
| G-4 | Fourth and fifth commands | At least 1 each: the wording paragraph names review wording ("review this change", a second opinion) as never matching, and the numbered-re-invocation sentence lists `/dev review` | FAIL: `0` and `0` |
| G-5 | `grep -E '^Wording selects only' ... \| grep -c 'review'` | At least 1: the closing line lists `/dev review` among the named playbooks selected only by their name | FAIL: `0` |
| G-6 | Route 1 grep | At least 1: a sentence says a change-mode `/dev review` of a change's worktree or branch applies both interrupted-sync checks to that change only, and a document or hosted-triage review checks nothing, beside the `/dev discovery` and `/dev learn` sentences | FAIL: `0` |

## Story 2: every `dev` caller uses `dev`'s own review rules and runner

### Copies (the move is a copy, not a rewrite)

Only these differences may appear: the opening block after the kept `#` heading (callers; for `cross-review.md`, in place of the "Explicit use only" paragraph), and on-the-spot repoints of the old-side lines listed below to `dev`'s references and runner. Run from the repository root.

```bash
body() { if [ "$(head -1 "$1")" = "---" ]; then awk 'f>=2{print} /^---$/{f++}' "$1"; else cat "$1"; fi; }   # drop frontmatter only when present, keep later '---' lines
copycheck() {   # prints changed lines that no allowed pattern explains
  [ -f "$2" ] || { echo "missing copy: $2"; return 1; }
  diff <(body "$1") "$2" | grep -E '^[<>]' \
    | grep -vE '^[<>] .*(references/|scripts/|<skill-dir>|`dev`|/dev|host-adapters|\.\./dev/|[Ee]xplicit use)' \
    | grep -vE '^[<>] $'
}
copycheck skills/cross-review/SKILL.md                      skills/dev/references/cross-review.md
copycheck skills/cross-review/references/review-continuity.md skills/dev/references/cross-review-review-continuity.md
copycheck skills/cross-review/references/codex.md           skills/dev/references/cross-review-codex.md
copycheck skills/cross-review/references/claude.md          skills/dev/references/cross-review-claude.md
copycheck skills/cross-review/references/coderabbit.md      skills/dev/references/cross-review-coderabbit.md
# then read the full diffs by eye:
for p in SKILL:cross-review references/review-continuity:cross-review-review-continuity references/codex:cross-review-codex references/claude:cross-review-claude references/coderabbit:cross-review-coderabbit; do
  diff <(body "skills/cross-review/${p%%:*}.md") "skills/dev/references/${p##*:}.md"; done
```

Filter self-test, run at baseline in the scratchpad (outputs captured): a fixture built from `skills/cross-review/SKILL.md`'s body with the four `references/…` pointers repointed to `cross-review-…` names and the "Explicit use only" paragraph replaced by a `**Callers.** `dev` …` line gives no `copycheck` output. The same fixture with Step 4's "Never reject a finding for lacking a run" reworded to "Reject any finding that lacks a run" prints the changed Triage line (`<` and `>`). A rewording on a line that already names a pointer (for example Step 3's "Never poll it and never put a timeout on it", on the line that names `dev`) is excused by the filter. So `copycheck` cannot judge a hunk on a pointer line, and the full diff is read by eye against this list.

Old-side lines allowed to change (line numbers in the baseline files, frontmatter included):

- `SKILL.md` (→ `cross-review.md`): 13 (Explicit use only paragraph, rewritten as the callers: the lifecycle's Phase 4 and Phase 5, the `team` playbook, the `learn` playbook, the discovery playbook's document review, and `playbook-review.md`; the sentence that the reviewer never edits, posts, commits or merges and that the caller applies fixes and does every service write is kept); 29 (the `references/…` pointers → `cross-review-*.md`); 38-40 (`<skill-dir>` is `dev`'s real directory; `scripts/cross-review.sh` from it); 42 (host adapters reference → `host-adapters.md`); 54 (`references/coderabbit.md` → `cross-review-coderabbit.md`); 60 (only if a pointer changes). Steps 1 to 5, the Result fields, the convergence rule (fifteen passes per round) and the Gotchas are unchanged. Lines 1-8 (frontmatter) are dropped.
- `references/review-continuity.md`: pointers to `dev`'s completion, the coderabbit reference and the other references only (lines 3, 9, 26 name `dev`; line 36 and 38 name the repository's designated review rules and stay).
- `references/codex.md` and `references/claude.md`: `claude.md` line 12's "host adapters reference in `dev`" → `host-adapters.md`; `scripts/cross-review.sh` on line 3 of both stays valid (the script sits at `scripts/` in `dev` too).
- `references/coderabbit.md`: the `github` pointer on line 3 stays (`github` is still a sibling skill); only a pointer to the review-continuity or codex reference may change.

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| K-1 | `copycheck` for `cross-review.md` | No output; the full diff shows only the callers block and the allowed lines; every other line byte-identical | FAIL: "missing copy: skills/dev/references/cross-review.md" |
| K-2 | `copycheck` for `cross-review-review-continuity.md` | Same | FAIL: "missing copy" |
| K-3 | `copycheck` for `cross-review-codex.md` | Same | FAIL: "missing copy" |
| K-4 | `copycheck` for `cross-review-claude.md` | Same | FAIL: "missing copy" |
| K-5 | `copycheck` for `cross-review-coderabbit.md` | Same | FAIL: "missing copy" |
| K-6 | Headings unchanged: `grep -c '^#\{1,3\} '` on each old file and its copy | Same count, same order: 8 (`SKILL.md`), 5, 3, 3, 4; none added, removed or renamed (the callers go in a paragraph, not a heading) | FAIL: files absent (old counts 8, 5, 3, 3, 4 recorded) |
| K-7 | The callers are stated: `grep -cE 'Phase 4' ...; grep -c 'Phase 5' ...; grep -c 'playbook-team\|`team`' ...; grep -c 'playbook-learn\|`learn`' ...; grep -c 'playbook-discovery\|discovery' ...; grep -c 'playbook-review' skills/dev/references/cross-review.md` | Each at least 1 | FAIL: file absent |

### Callers

```bash
# C-1: Phase 4 reads dev's reference, not the skill.
awk '/^\*\*Phase 4/,/^\*\*Phase 5/' skills/dev/references/lifecycle.md | grep -cE '`cross-review` skill|with `cross-review`|give `cross-review`|`cross-review` describes'
awk '/^\*\*Phase 4/,/^\*\*Phase 5/' skills/dev/references/lifecycle.md | sed -n 2,4p | grep -c 'cross-review\.md'
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| C-1 | The two commands above (old-form phrases; the first lines name `cross-review.md`) | `0` and at least `1`: Phase 4 (review, triage, record, delta and re-evaluation lines `lifecycle.md:70-72,75,83`) reads `cross-review.md` | FAIL: `4` old-form phrases; `0` naming `cross-review.md` on the opening lines |
| C-2 | `completion.md`: `grep -n '\.\./' skills/dev/references/completion.md`; `grep -c 'cross-review-' skills/dev/references/completion.md` | The Sibling skills line lists `../github` (and no `../cross-review`: `cross-review` is `dev`'s own reference); hosted triage (step 4) and the Caller gate point at `cross-review.md`, and the review-continuity and coderabbit pointers (`:10,21,24`) at `cross-review-review-continuity.md` and `cross-review-coderabbit.md`; count of `cross-review-` at least 3 | FAIL: line 5 lists `../cross-review`; count `0` |
| C-3 | `host-adapters.md`: lines naming the skill and its script (`:3,15,42`) | Line 3 says `cross-review.md` points here; line 15's table row names the cross-model reviewer without the skill name or as `cross-review.md`; line 42 runs `dev`'s `scripts/cross-review.sh`, not "the `cross-review` skill's" | FAIL: all three name the skill; `grep -c 'cross-review.md\|scripts/cross-review.sh'` gives `0` |
| C-4 | `dev-state.md:17`: `grep -c 'cross-review-review-continuity' skills/dev/references/dev-state.md` | At least 1: the ledger location is described by `dev`'s review-continuity reference | FAIL: `0` (names "`cross-review`'s review-continuity reference") |
| C-5 | `playbook-discovery.md`: `grep -c 'cross-review\.md' ...`; the three hits at `:55,87,341` | Step 3.3's document-mode review and the two fixed template pointers name `cross-review.md`, not "`cross-review` in document mode" | FAIL: `0`; three old-form hits |
| C-6 | `playbook-learn.md:52`: `grep -c 'cross-review\.md' skills/dev/references/playbook-learn.md` | At least 1: `cross-review.md` owns convention learning | FAIL: `0` |
| C-7 | `team-preflight.md:20`: `grep -n 'skills/dev/scripts/cross-review.sh' skills/dev/references/team-preflight.md` | One hit: the runner check names `skills/dev/scripts/cross-review.sh` (presence, `bash -n`), beside the CLI check | FAIL: no hit (names "`cross-review`'s script") |
| C-8 | `playbook-team.md` and `team-merge-gate.md` still name no old path: `grep -n 'cross-review' skills/dev/references/playbook-team.md skills/dev/references/team-merge-gate.md` | Only the merge-gate's (lines 18 and 22) generic "converged cross-review" wording; no `skills/cross-review` or "`cross-review` skill" | PASS (control): two generic hits in `team-merge-gate.md` (lines 18, 22); must stay |

### Names resolved: no new-side caller names the old skill

```bash
# N-1: nothing under skills/dev (scripts excluded: byte copies, checked by cmp), AGENTS.md or README.md names the old skill as something to load or run.
grep -rnE '`cross-review`|cross-review skill|skills/cross-review|\.\./cross-review' skills/dev AGENTS.md README.md --exclude-dir=scripts | cut -c1-120
# Pointers inside dev resolve.
for f in skills/dev/SKILL.md skills/dev/references/*.md; do
  grep -hoE '`(references|scripts|assets)/[^` ]+`' "$f" | tr -d '`' | sort -u \
    | while read -r p; do [ -e "skills/dev/$p" ] || echo "$f: missing $p"; done
done
for f in cross-review playbook-review cross-review-review-continuity cross-review-codex cross-review-claude cross-review-coderabbit; do
  grep -hoE '`[a-z-]+\.md`' "skills/dev/references/$f.md" | tr -d '`' | sort -u \
    | while read -r p; do [ -e "skills/dev/references/$p" ] || [ -e "skills/dev/$p" ] || echo "$f: unresolved $p"; done
done
grep -rn 'cross-review' skills/dev AGENTS.md README.md REVIEW.md .coderabbit.yaml scripts --exclude-dir=scripts-no-such | grep -v '^skills/dev/scripts/' | cut -c1-110
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| N-1 | First command | Exactly two hits survive: `AGENTS.md` (the Merge policy's reserved-path list, which still names `skills/cross-review/scripts/…` because the old runner is reserved during the overlap) and `README.md`'s `cross-review` row (the skill still exists). Any other hit is a legitimate overlap mention only if it says the old skill exists until retirement and is not a pointer to load or run; record each | FAIL: 20 hits at baseline (`lifecycle.md:70,71,72,75,83`, `completion.md:5,10,21,21,24`, `host-adapters.md:3,42`, `playbook-discovery.md:55,87,341`, `team-preflight.md:20`, `dev-state.md:17`, `playbook-learn.md:52`, plus the two survivors `AGENTS.md:113` and `README.md:28`; `host-adapters.md:15` names the skill in a table cell) |
| L-1 | First loop in the block | Prints nothing: every `references/…` or `scripts/…` named under `dev` resolves | PASS (control) for existing files; recheck with the new pointers |
| L-2 | Second loop | Prints nothing: every bare `*.md` name in the six new references resolves (`review-ledger.md` is a ledger file name, not a pointer, and is excused by eye) | FAIL: files absent |
| L-3 | Last `grep` (new-side design grep) | Every hit is `dev`'s own `cross-review.md` and `cross-review-*.md`, `scripts/cross-review.sh` in `dev`, the Merge policy's reserved paths, `README.md`'s `cross-review` row, `lifecycle.md`'s `Cross-review:` contract lines, or `team-merge-gate.md`'s generic wording; `REVIEW.md`, `.coderabbit.yaml` and `scripts/` have none | FAIL on content: baseline hits are the N-1 lines |
| L-4 | `scripts/check-refs.sh` | Exit 0 with the new files, and it does not hide a prose pointer: follow each pointer in the callers by eye | PASS (control): exit 0 |

### Scripts: byte-for-byte copies

```bash
for f in cross-review.sh test-cross-review.sh; do
  cmp <(git show origin/main:skills/cross-review/scripts/$f) skills/dev/scripts/$f; echo "$f rc=$?"
  [ "$(git ls-tree origin/main skills/cross-review/scripts/$f | cut -c1-6)" = "$(stat -c %a skills/dev/scripts/$f | sed 's/^/100/')" ] && echo "$f mode ok" || echo "$f mode differs"
done
bash skills/dev/scripts/test-cross-review.sh | tail -1
bash skills/cross-review/scripts/test-cross-review.sh | tail -1
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| S-1 | `cmp` of `cross-review.sh` against `origin/main:skills/cross-review/scripts/cross-review.sh` | No output, `rc=0` (every guard fix on main is in the copy; if `origin/main` moved, compare to the new tip) | FAIL: `cmp: skills/dev/scripts/cross-review.sh: No such file or directory`, `rc=2` |
| S-2 | `cmp` of `test-cross-review.sh` against its `origin/main` source | No output, `rc=0` | FAIL: "No such file", `rc=2` |
| S-3 | The mode lines (executable on main, as `git ls-tree` shows) | Both print `mode ok` | FAIL: files absent, so both print `mode differs` |
| S-4 | The copied suite and the old suite | Both end `111 passed, 0 failed` (stubs on `PATH`, no network, no real `codex` or `claude`); the copy locates `cross-review.sh` beside itself via `BASH_SOURCE` | FAIL: `bash: skills/dev/scripts/test-cross-review.sh: No such file or directory`; the old suite prints `111 passed, 0 failed` (control) |
| S-5 | Neither script names the old path: `grep -n 'skills/cross-review\|SKILL.md' skills/dev/scripts/cross-review.sh skills/dev/scripts/test-cross-review.sh` | No output (also true of the old files, so the copies stay byte-identical) | FAIL: grep error, files absent; old files print nothing (control) |

## Story 3: both `team` entries preflight the runner `dev` uses

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| T-1 | `grep -n 'skills/dev/scripts/cross-review.sh' skills/dev/references/team-preflight.md skills/team/references/preflight.md` | One hit in each file, on the line that checks presence and `bash -n`, beside the CLI start check | FAIL: no hit in either (exit 1) |
| T-2 | `git diff --stat origin/main -- skills/team` and `git diff -U0 origin/main -- skills/team` | One file, `skills/team/references/preflight.md`, one hunk on the runner line (1 insertion, 1 deletion); the rest of the file and every other file under `skills/team/` byte-identical | FAIL on content: empty diff at baseline (the line has not changed) |
| T-3 | `diff <(sed 's/`team-run-state.md`/`run-state.md`/' skills/dev/references/team-preflight.md) skills/team/references/preflight.md` read before and after | The runner-path line is identical in the two files after the change; any other difference is the pre-existing one. Record the diff before (baseline hunks at lines 3, 15 and others, none on line 20) and after (still none on line 20) | PASS (control): baseline line 20 is identical in both files; must stay identical |
| T-4 | Paper replay: `/team feat-a feat-b` and `/dev team feat-a feat-b`, `skills/dev/scripts/cross-review.sh` missing or failing `bash -n` | Each entry's preflight check list names `skills/dev/scripts/cross-review.sh` (presence and `bash -n`); the playbook's "Any failure: say which check failed and stop, before starting any change" applies, so no worker launches. Record the quoted line in each file | FAIL: both lines name only "`cross-review`'s script" (the old skill's runner), so a broken `dev` runner passes preflight |

## Story 4: the Merge policy reserves both runners

```bash
git diff -U0 origin/main -- AGENTS.md | grep -c '^@@'
for p in skills/cross-review/scripts/cross-review.sh skills/dev/scripts/cross-review.sh skills/cross-review/scripts/test-cross-review.sh skills/dev/scripts/test-cross-review.sh; do
  printf '%s %s\n' "$p" "$(grep -c "$p" AGENTS.md)"; done
git diff --word-diff=porcelain -U0 origin/main -- AGENTS.md | grep -E '^-[^-]'
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| M-1 | First command | `1`: one hunk, in the Merge policy paragraph (`AGENTS.md:113`) | FAIL: `0` |
| M-2 | Second command: the four paths | `1` for each, all inside the sentence that hands the merge back to the user for "a security guard in a bundled script" (so a `test-cross-review.sh` suite may be named by its full path or as "its `test-cross-review.sh` regression tests" for each runner) | FAIL: `skills/dev/scripts/cross-review.sh 0` and no `skills/dev` suite; the two old paths are named (`1`, and `test-cross-review.sh` appears once) |
| M-3 | Third command (words removed) | Empty, or only words of the clause that names the two old paths being reworded to name both pairs; nothing else in the policy loses a word (the merge conditions, the other reserved paths, `github`'s `pr-status.sh`, `pr-evidence.py`, `wait-for-*.sh`, `.github/workflows/`, the privacy checks, `REVIEW.md`, `.coderabbit.yaml`, the Code Review Rules section) | PASS (control): empty at baseline |
| M-4 | Paper replay: a PR changing only `skills/dev/scripts/cross-review.sh`, then only `skills/dev/scripts/test-cross-review.sh`, then the same two for `skills/cross-review/scripts/`, under the `team` playbook | The policy hands each back to the user (reserved security guard); the owner merges. Record the quoted clause | FAIL for the two `skills/dev/scripts` paths (not named); PASS (control) for the two old paths |
| M-5 | The policy still names both `team` entries: `grep -c 'the `team` skill, or the `team` playbook of `dev`' AGENTS.md` | `1` | PASS (control): `1`; must stay |

## Story 5: old folders frozen, provenance kept

```bash
git diff --exit-code origin/main -- skills/cross-review skills/learn skills/discovery skills/github skills/arch-review skills/spec-writer skills/linear skills/verify-change skills/dev/LICENSE.txt; echo $?
git diff --exit-code origin/main -- skills/team ':!skills/team/references/preflight.md'; echo $?
git diff origin/main -- skills/dev/SKILL.md | grep -E '^[-+](license:|  upstream:)'
git diff --name-only origin/main
```

| ID | Check | Expected | Baseline result |
|---|---|---|---|
| F-1 | First command | `0`, no output: `skills/cross-review/`, `learn`, `discovery`, `github`, the other old folders and `skills/dev/LICENSE.txt` are byte-for-byte unchanged | PASS (control): `0` |
| F-2 | Second command | `0`: `skills/team/` is unchanged except its preflight (T-2 covers the line) | PASS (control): `0` |
| F-3 | Third command | A `license:` line that names the CodeRabbit throttling rule (adapted from fx/skills `fx-review`) beside the existing parts, and a `metadata.upstream` that keeps the three existing pins unchanged and appends one commit-pinned fx/skills URL ending `816328e…` (or its full SHA) for `fx-review`; `LICENSE.txt` unchanged (F-1) | FAIL on content: no output at baseline |
| F-4 | ``grep -cE '^.{2}`cross-review`' README.md`` and ``git diff -U0 origin/main -- README.md`` (neither command uses a pipe, so the cell reads the same as source and rendered) | `1` (the row stays: the skill exists during the overlap), and the diff shows exactly one `@@` hunk, in the `dev` row, which now lists the review playbook: ``grep -cE '^.{2}`dev`.*spec, review' README.md`` prints `1` | FAIL on content: row present (`1`), hunks `0`, playbook list lacks review (`0`) |
| F-5 | Third command's `grep -c 'MIT'` and the fx/skills pin for `learn` | The existing `3de675e…` and `4b1010d` pins are unchanged lines of text inside the new `upstream` value | NOT RUN until the field is edited |
| F-6 | Fourth command: nothing else changed | Only `skills/dev/SKILL.md`; the six new references (`playbook-review.md`, `cross-review.md`, `cross-review-review-continuity.md`, `cross-review-codex.md`, `cross-review-claude.md`, `cross-review-coderabbit.md`); `skills/dev/references/{lifecycle,completion,host-adapters,dev-state,playbook-discovery,playbook-learn,team-preflight}.md`; `skills/dev/scripts/{cross-review,test-cross-review}.sh`; `skills/team/references/preflight.md`; `AGENTS.md` (Merge policy only); `README.md` (the `dev` row only); and `openspec/changes/feat-dev-cross-review/**` (or its archive path). No `skills/cross-review/*`, `skills/learn/*`, `skills/discovery/*`, `skills/github/*`, other `skills/team/*`, `skills/dev/scripts/dev-state*`, `skills/dev/scripts/test-dev-state*`, `skills/dev/scripts/eval-export.sh`, `REVIEW.md`, `.coderabbit.yaml`, `.github/*`, `scripts/*` | PASS (control): baseline lists only the change folder |

### Validation and descriptions

| ID | Command and check | Expected | Baseline result |
|---|---|---|---|
| V-1 | `for d in skills/*/; do agentskills validate "$d"; done` | Every skill valid | PASS (control): prints nothing |
| V-2 | `scripts/check-descriptions.sh` | Exit 0; `dev`'s description still opens with the explicit-use sentence | PASS (control): `0` |
| V-3 | `sed -n 's/^description: "\(.*\)"$/\1/p' skills/dev/SKILL.md \| wc -c`, and the playbook list: `... \| sed -n 's/.*through the \(.*\) playbooks;.*/\1/p' \| grep -cw review` | At most 1025 bytes (1024 characters plus the newline); the list names `review`; no trigger-phrase list | FAIL on content: 831 bytes, and the list is "team, learn, discovery, spec, status, investigation, prototype, pickup, bug-fix, change or setup" (`0`) |
| V-4 | `scripts/check-refs.sh` | Exit 0 | PASS (control): `0` |
| V-5 | `scripts/check-private.sh` | Exit 0 over every tracked file, this change folder included (placeholders only: `owner/repo`, `feat-a`, `<draft>.md`) | PASS (control): `0` |
| V-6 | `for f in scripts/*.sh skills/*/scripts/*.sh; do bash -n "$f" \|\| echo "SYNTAX $f"; done`, then `for t in scripts/test-*.sh skills/*/scripts/test-*.sh; do bash "$t" >/dev/null 2>&1 \|\| echo "TESTFAIL $t"; done` | Prints nothing: the copied suite is among the `skills/*/scripts/test-*.sh` run | PASS (control): prints nothing (the copied suite does not exist yet, so only S-4 is red) |
| V-7 | `wc -l skills/dev/SKILL.md` | Under 500 | PASS (control): well under |
| V-8 | `for f in skills/dev/references/{playbook-review,cross-review,cross-review-review-continuity,cross-review-codex,cross-review-claude,cross-review-coderabbit}.md; do head -1 "$f"; wc -l < "$f"; done` | No `---` on line 1; `cross-review.md` about the old body's 60 lines plus the callers block | FAIL: files absent |
| V-9 | `grep -rniE -e '/ho[m]e/' -e '/va[r]/ho[m]e' -e '/User[s]/' skills/dev/references/{playbook-review,cross-review*}.md skills/dev/scripts/cross-review.sh openspec/changes/archive/feat-dev-cross-review/specs/manual-checks.md` | No output: no home path or machine specific in new files | FAIL: grep error on missing files; this file prints nothing (control) |

## Reading rules for the reviewer

- A check passes only on a quoted instruction. For the R, P and G cases, record the exact line of `SKILL.md` and of the selected reference that fixes the route and the writes.
- Do not accept `check-refs.sh` exit 0 as proof that a prose pointer is right; follow each named file by eye (L-1 to L-4).
- Known-and-accepted, not failures: the review procedure and its runner exist twice during the overlap (the old skill and `dev`), and both copies and both suites are reserved by the Merge policy; the copies keep their long sentences; Codex sessions may still name the `cross-review` skill until retirement; `skills/github/` text naming `cross-review` stays; README's `cross-review` row stays; the edit to `skills/team/references/preflight.md` is the one allowed frozen-folder edit.
- Out of scope, so any hit is a scope breach (F-6): edits to `skills/cross-review/`, `skills/learn/`, `skills/discovery/`, `skills/github/` or any other old folder; any change to the runner's behaviour or guards; improving a copied procedure beyond the allowed lines; `dev-state.py` and its tests; the retirement PR; a route renumbering.
