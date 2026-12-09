# Specs: Allow user-authorized unsigned change commits and narrow a recurring rule

## Story 1
When my instructions allow unsigned commits on change branches and no branch rule requires signatures, I want a `dev` run to commit unsigned from the start, so I can leave it running while the signing agent is locked.

### Acceptance criteria
- [ ] Without such an instruction, or with a branch rule that requires signatures, a signing or SSH-agent failure still stops the run.
- [ ] With the instruction, every commit-creating step on the change branches it covers (merge commits included) is unsigned; none on a branch it doesn't cover or on the default branch is.
- [ ] A push transport other than the configured one is used only when the user's instructions name it.
- [ ] A named fallback is the exception to the stop for publishing only: a non-forced push of a change branch that failed with an agent error is retried through it with the same refs, a delete or any other push still stops, a fallback that can't express that push is not run, and the run carries on only if it succeeds; `team` preflight accepts it only as a dry run of a `git push` command against the probe ref, and runs no other kind.
- [ ] A branch rule that requires signatures makes the run sign those commits, even with `commit.gpgsign` off.
- [ ] A `team` worker's launch prompt carries the user's instructions on both exceptions, doesn't forbid them, and still forbids working around a denial.
- [ ] No other text under `skills/` contradicts this rule.

## Story 2
When a `team` run will not sign commits, I want its preflight to skip the signing probe, so I can start it with the agent locked.

### Acceptance criteria
- [ ] The probe runs when a branch rule requires signatures on a first-layer branch, whatever the user's instructions say.
- [ ] The probe runs when `commit.gpgsign` is `true` and the instructions don't allow unsigned commits on every change branch in the request.
- [ ] Otherwise the probe is skipped.
- [ ] The supervisor gives the probe the branch-rule answer, whether unsigned commits are allowed on every one of those branches, and any named push fallback; the probe reads `commit.gpgsign` in its own worktree, and every boolean spelling counts.
- [ ] Preflight reads signature rules for each change's first-layer branch name, before it exists, never for the probe branch, an unrelated one or a later layer that may never be created (the worker reads that one itself); rules that can't be determined count as requiring signatures, while a host saying the repository's plan has no branch rules means none.

## Story 3
When two consecutive review passes break the same rule's previous fix, I want the next fix to first consider removing or narrowing that mechanism, so I can stop spending passes on new cases for it.

### Acceptance criteria
- [ ] The choice and its reason are recorded in the review ledger; adding another case stays allowed with a stated reason.
- [ ] The finding is still fixed, the round still converges only with no blocker left, and the pass limit is unchanged.
