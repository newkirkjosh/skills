# Sprint Contract: Allow user-authorized unsigned change commits and narrow a recurring rule
**Change:** fix-dev-signing-and-recurrence
**Date:** 2026-12-08
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 506475025a2e72b59ed91e9c9255a7ea80e14fb5
Evaluator: fresh Claude subagent on history-free exports, VERDICT: PASS.
No test author: docs-only change with no mechanically checkable behaviour, so each item is a manual reading check by the evaluator.

- [x] Without the user's instruction, a signing or SSH-agent failure stops the run (`skills/dev/SKILL.md` Gotchas).
- [x] With a branch rule that requires signatures, commits stay signed and a signing failure stops the run.
- [x] With the instruction and no such rule, every commit on the change's branches is unsigned, merge commits included; probed with a failing signer: plain `commit` and `merge` failed, both `-c commit.gpgsign=false` forms succeeded with no `gpgsig` header.
- [x] No commit on the default branch is unsigned.
- [x] Another push transport is used only when the user's instructions name it.
- [x] A push that fails with an agent error is retried through the named fallback, and the run carries on only if it succeeds.
- [x] `team` preflight does the same, with `--dry-run` and the probe ref.
- [x] No other text under `skills/` contradicts the rule.
- [x] The preflight signing probe runs when a branch rule requires signatures, whatever the instructions say.
- [x] It runs when `commit.gpgsign` is `true` and the instructions don't allow unsigned commits.
- [x] It is skipped otherwise.
- [x] When the later of two consecutive passes breaks the earlier one's fix, the next fix batch first considers removing or narrowing the mechanism.
- [x] The choice and reason go in the ledger, and another case stays allowed with a stated reason.
- [x] The finding is still fixed, convergence still needs no open blocker, and the pass limit is unchanged.

Evaluator's runs at 5064750: validator (5 skills), description, reference and privacy checks clean; a failing signer made plain `commit` and `commit-tree -S` fail while both unsigned forms succeeded. Bundled script suites were not rerun (no script changed).

Earlier evaluator's runs at 91516c5 (same scripts): `bash -n` clean; `test-cross-review.sh` 111/0, `test-eval-export.sh` 12/0, `test-dev-state.sh`, `test-check-refs.sh`, `test-install.sh` and `test-pr-evidence.sh` passed. `verify-change/scripts/test-scripts.sh` 97/5: the same five `web:` cases fail on the base export, and this change doesn't touch `verify-change`.

Not run: a live session invoking the changed `dev` rules (it would make live writes).

Noted, not a contract item: neither rule says how to check that a branch rule requires signatures, or what to do when the rules can't be read.
