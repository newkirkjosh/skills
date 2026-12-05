# Specs: dev cross-review

## Story 1: `/dev review` runs a review I ask for
When I say `/dev review …` for a committed change, a draft document or a PR's hosted findings, I want `dev` to run the same review `cross-review` runs today and return its result, so `/dev` is the only command I need.

### Acceptance criteria
- [ ] A request starting `/dev review` (followed by whitespace or the end of the request) selects `references/playbook-review.md` by name only, after route 1 and before the write-free, setup, pickup and new-work routes; `/dev team`, `/dev learn`, `/dev discovery` and `/dev spec` still select their playbooks, and no route number changes.
- [ ] Wording without the playbook's name ("review this change", "get a second opinion", `/dev review-cache` as a change name) never selects it, and a numbered `team` re-invocation never does.
- [ ] Route 1 applies its interrupted-sync checks to the named change when a change-mode review targets a change's worktree or branch, and checks nothing for a document or hosted-triage review.
- [ ] The playbook states its write scope (the review ledger in its out-of-tree location, scratch prompt and log files, the runner's temporary directory) and terminal report (the Result) first; it never edits the reviewed work, commits, pushes, posts, replies to or resolves threads, or merges, and it is not a coordinator run (no Scope Brief, change folder, lifecycle worktree or role spawn).
- [ ] It follows `references/cross-review.md` for the mode, ledger, prompt, run, triage, convergence and result, with the same procedure as `skills/cross-review/SKILL.md`.

## Story 2: every `dev` caller uses `dev`'s own review rules and runner
When the lifecycle, the `team` playbook, the `learn` playbook or the discovery playbook needs a cross-model review, I want it to read `dev`'s `cross-review.md` and run `dev`'s `scripts/cross-review.sh`, so nothing new-side depends on the old skill.

### Acceptance criteria
- [ ] `cross-review.md` and the four `cross-review-*.md` references carry the old skill's rules unchanged except for pointers, which resolve inside `dev` (`cross-review-codex.md`, `scripts/cross-review.sh` from `dev`'s real directory, `host-adapters.md`).
- [ ] `lifecycle.md` Phase 4 and Phase 5, `completion.md`, `host-adapters.md`, `dev-state.md`, `playbook-discovery.md` (its document review and template pointers), `playbook-learn.md` and `team-preflight.md` point at `dev`'s references and runner; no new-side file names the `cross-review` skill or `skills/cross-review/` as something to load or run.
- [ ] `skills/dev/scripts/cross-review.sh` and `test-cross-review.sh` are byte-for-byte copies of the files on `origin/main`, and the copied suite passes.

## Story 3: both `team` entries preflight the runner `dev` uses
When either `team` entry starts a run, I want its preflight to check `skills/dev/scripts/cross-review.sh`, so a broken runner stops the run before any worker launches.

### Acceptance criteria
- [ ] `skills/dev/references/team-preflight.md` and `skills/team/references/preflight.md` both name `dev`'s runner for the presence and `bash -n` check.
- [ ] That runner-path line is the only change under `skills/team/`.

## Story 4: the Merge policy reserves both runners
I want both runner copies and both regression suites handed back to the owner for merge during the overlap.

### Acceptance criteria
- [ ] `AGENTS.md`'s Merge policy names `skills/cross-review/scripts/cross-review.sh`, `skills/dev/scripts/cross-review.sh` and both `test-cross-review.sh` suites as reserved security guards; nothing else in the policy changes.

## Story 5: old folders frozen, provenance kept
I want the old skills untouched and the adapted part credited.

### Acceptance criteria
- [ ] `skills/cross-review/`, `skills/learn/`, `skills/discovery/`, `skills/github/` and `skills/team/` (except Story 3's line) are byte-for-byte unchanged.
- [ ] `dev`'s `license:` names the CodeRabbit throttling rule and `metadata.upstream` adds its commit-pinned fx/skills URL; `LICENSE.txt` is unchanged.
- [ ] Every skill validates; `check-descriptions.sh`, `check-refs.sh`, `check-private.sh` and `bash -n` pass; every `test-*.sh` suite passes; the description stays at most 1024 characters.
