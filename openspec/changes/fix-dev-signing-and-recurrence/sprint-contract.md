# Sprint Contract: Allow user-authorized unsigned change commits and narrow a recurring rule
**Change:** fix-dev-signing-and-recurrence
**Date:** 2026-12-08
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 91516c565327b1bc2778dadbcd17a940206a84e5
Evaluator: fresh Claude subagent on history-free exports, VERDICT: PASS.
No test author: docs-only change with no mechanically checkable behaviour, so each item is a manual reading check by the evaluator.

- [x] Without the user's instruction, a signing or SSH-agent failure stops the run (`skills/dev/SKILL.md` Gotchas).
- [x] With a branch rule that requires signatures, commits stay signed and a signing failure stops the run.
- [x] With the instruction and no such rule, every commit on the change's branches is unsigned, merge commits included; probed with a failing signer: plain `commit` and `merge` failed, both `-c commit.gpgsign=false` forms succeeded with no `gpgsig` header.
- [x] No commit on the default branch is unsigned.
- [x] Another push transport is used only when the user's instructions name it.
- [x] No other text under `skills/` contradicts the rule.
- [x] The preflight signing probe runs when a branch rule requires signatures, whatever the instructions say.
- [x] It runs when `commit.gpgsign` is `true` and the instructions don't allow unsigned commits.
- [x] It is skipped otherwise.
- [x] After a repeat break of one rule, the next fix batch first considers removing or narrowing the mechanism.
- [x] The choice and reason go in the ledger, and another case stays allowed with a stated reason.
- [x] The finding is still fixed, convergence still needs no open blocker, and the pass limit is unchanged.

Evaluator's runs: validator (5 skills), description, reference and privacy checks and `bash -n` clean; `test-cross-review.sh` 111/0, `test-eval-export.sh` 12/0, `test-dev-state.sh` passed, `test-check-refs.sh`, `test-install.sh`, `test-pr-evidence.sh` passed. `verify-change/scripts/test-scripts.sh` 97/5: the same five `web:` cases fail on the base export, and this change doesn't touch `verify-change`.

Not run: a live session invoking the changed `dev` rules (it would make live writes).

Noted, not a contract item: `team` preflight's `git push --dry-run` still uses the configured transport, so a locked agent that also serves SSH push fails preflight even with a push fallback named.
