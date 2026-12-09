# Sprint Contract: Allow user-authorized unsigned change commits and narrow a recurring rule
**Change:** fix-dev-signing-and-recurrence
**Date:** 2026-12-08
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 23fab3574df87c1314b21ba8310c2c4170e5ee66
Evaluator: fresh Claude subagent on history-free exports, VERDICT: PASS.
Cross-review: codex, 12 pass(es), converged at de49dd3
No test author: docs-only change with no mechanically checkable behaviour, so each item is a manual reading check by the evaluator.

- [x] Without the user's instruction, or with a branch rule requiring signatures, a signing or SSH-agent failure stops the run.
- [x] With the instruction and no rule, every commit on a covered change branch is unsigned, merges included; none on an uncovered or the default branch is. Probed with a broken signer.
- [x] Another push transport is used only when the user's instructions name it.
- [x] A named fallback only publishes: a non-forced change-branch push is retried with the same refs; deletes and other pushes stop; the run carries on only on success.
- [x] `team` preflight runs a fallback only as a dry run of a `git push` command against the probe ref, and no other kind.
- [x] A signature rule on a change branch or on the default branch makes the run sign, even with `commit.gpgsign` off. Probed with a stub signer.
- [x] The preflight signing probe is skipped when unsigned commits are allowed on every change branch in the request and the default branch requires no signatures.
- [x] Preflight looks up no other branch; a change branch that requires signatures is the worker's own read.
- [x] Otherwise it runs when the repository signs commits: `commit.gpgsign` true in the probe's worktree (any boolean spelling), or a branch rule requires signatures.
- [x] The supervisor tells the probe whether the permission covers every change branch, and any named push fallback.
- [x] The `team` worker prompt carries the user's instructions on both exceptions, doesn't forbid them, and still forbids working around a denial.
- [x] Rules that can't be determined count as requiring signatures; a host saying the plan has no branch rules means none.
- [x] When a later pass breaks the earlier pass's fix, the next fix batch first considers removing or narrowing the mechanism.
- [x] The choice and reason go in the ledger, and another case stays allowed with a stated reason.
- [x] The finding is still fixed, convergence still needs no open blocker, and the pass limit is unchanged.
- [x] No other text under `skills/` contradicts these rules.

Evaluator's runs at 23fab35: validator (5 skills), description, reference and privacy checks clean; unsigned-commit, forced-signing, boolean-spelling and dry-run-push probes behaved as stated. No script changed, so bundled suites were not rerun. Earlier at 9d46736 the rules read answered `[]` for nonexistent branch names.

Earlier evaluator's runs at 91516c5 (same scripts): `bash -n` clean; `test-cross-review.sh` 111/0, `test-eval-export.sh` 12/0, `test-dev-state.sh`, `test-check-refs.sh`, `test-install.sh` and `test-pr-evidence.sh` passed. `verify-change/scripts/test-scripts.sh` 97/5: the same five `web:` cases fail on the base export, and this change doesn't touch `verify-change`.

Not run: a live session invoking the changed `dev` rules (it would make live writes), and a repository with a real signature rule or the plan-has-no-rules answer during evaluation.

Noted, not contract items: the push fallback covers push only, so a locked SSH agent can still fail a `git fetch` over SSH.
