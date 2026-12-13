# Sprint Contract: Require evidence for a bug-fix root cause
**Change:** feat-root-cause-evidence
**Date:** 2026-12-13
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 0c4188bdf79da2889ce03eb10251b03eb91fd0d0
Evaluator: fresh Claude subagent on history-free exports, VERDICT: PASS.
Cross-review: codex, 1 pass(es), converged at 0c4188b
No test author: docs-only change with no mechanically checkable behaviour, so each item is a manual reading check by the evaluator.

- [x] Step 2 defines an established root cause: the failing source has been read and the other plausible sources ruled out, each with its evidence.
- [x] A match on error text, a log line or a version number alone is called a hypothesis.
- [x] When the root cause can't be established, the stop reports the missing evidence, the open hypotheses and what would settle each, and creates no artifacts.
- [x] Step 4 requires `design.md` to state the root cause, its evidence and the alternatives ruled out.
- [x] No other file under `skills/` changed (`diff -r base/skills head/skills`: only `dev/references/playbook-bug-fix.md`, lines 6 and 8).
- [x] Nothing under `skills/` contradicts the new wording.

Evaluator's runs at 0c4188b: `agentskills validate` (6 skills), `check-descriptions.sh` and `check-refs.sh` clean. `check-private.sh` could not run in the history-free export; the coordinator ran it in the worktree at 0c4188b: exit 0.

Not run: a live bug-fix session using the new rule.
