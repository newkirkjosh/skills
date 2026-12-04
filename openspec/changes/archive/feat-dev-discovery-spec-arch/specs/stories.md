# Specs: dev discovery, spec and arch-review

## Story 1: `/dev discovery` runs product discovery
When I say `/dev discovery …` for an idea, I want `dev` to run the same discovery pipeline `discovery` runs today, so `/dev` is the only command I need.

### Acceptance criteria
- [ ] A request starting `/dev discovery` selects `references/playbook-discovery.md`, after the interrupted-sync check and before the write-free, setup, pickup and new-work routes; `/dev team` and `/dev learn` still select their playbooks, and no route number changes.
- [ ] Wording without the playbook's name ("is this idea worth building", "write job stories") never selects it, and a numbered `team` re-invocation never does; unrelated change state does not block `/dev discovery`.
- [ ] The playbook states its write scope (discovery artifacts in the plans directory, the viability review ledger) and terminal report first; it gives the same procedure as `skills/discovery/` (entry detection, phases 0–3, verification, handoff), its viability review still calls the `cross-review` skill in document mode, and its `arch-review` and `dev` pointers resolve to `dev`'s references and routes.
- [ ] Its output still feeds `change`: the handoff names `/dev <feat-name>` for a story group, and it starts no change, branch, issue or lifecycle itself.

## Story 2: `/dev spec` writes a change folder and stops
When I say `/dev spec <feat-name>`, I want the change folder written in the change's worktree and the verified path reported, with nothing else started.

### Acceptance criteria
- [ ] A request starting `/dev spec` selects `references/spec-writer.md` by name only, after route 1 checks the named change for an interrupted sync.
- [ ] It creates or reuses the change's worktree, writes the setup artifacts there (proposal, stories, design, tasks; no `issues.md` or `sprint-contract.md`), and stops at the verified path: no commit, push, issue, PR or lifecycle phase.
- [ ] A `design.md` that `/dev spec` writes for a change that isn't `bounded` (or has no Scope Brief) comes from `arch-review.md` in the same run; an existing one is preserved and approved on pickup.
- [ ] `playbook-change.md` and `playbook-bug-fix.md` load `spec-writer.md` (not the `spec-writer` skill), and `lifecycle.md`'s contract template and change-name rule point at it.

## Story 3: structure questions go to investigation with `arch-review.md`
When I ask `/dev how should I structure X`, `/dev where should Y live` or `/dev recommend a boundary for Z`, I want a design recommendation with its trade-offs and nothing written.

### Acceptance criteria
- [ ] Route 3 names structure questions explicitly and sends them to `playbook-investigation.md`, which reads `arch-review.md`, returns its recommendation and stops, writing nothing.
- [ ] An architectural change's design comes from `arch-review.md` (through `spec-writer.md`), and `scope-brief.md`'s Path table names it.

## Story 4: the old skills are untouched
I want the three old skills frozen and provenance unchanged.

### Acceptance criteria
- [ ] `skills/discovery/`, `skills/spec-writer/`, `skills/arch-review/` are byte-for-byte unchanged, and `skills/dev/scripts/` changes only as Story 5 says; `dev`'s `license:`, `metadata.upstream` and `LICENSE.txt` are unchanged.
- [ ] Only `skills/dev/`, `README.md`'s `dev` row, `AGENTS.md`'s internal-delegation example and this change folder change; every skill validates and `scripts/check-refs.sh`, `check-descriptions.sh` and `check-private.sh` pass.

## Story 5: the read-only helper reports the design-approval stop
When I run `dev-state.sh` on a change whose folder has a `design.md` no one approved, I want it to say the design is approved first, so it agrees with the lifecycle's entry table.

### Acceptance criteria
- [ ] A verified folder with no `scope-brief.md`, a `design.md` and no `issues.md` reports `Reconstruct Scope Brief (design approval first)`, whether the folder is read from a worktree, the branch or the default ref; with `issues.md`, or with no `design.md`, it reports `Reconstruct Scope Brief` as before.
- [ ] `dev-state.md` says so, and that the helper can't tell the `architectural`-Path case, which needs the reconstructed brief; no other inspection result changes.
- [ ] Route 2's `/dev spec` bullet names the archive check's fetch, so `SKILL.md`'s summary lists the same writes as `spec-writer.md`'s write scope.
