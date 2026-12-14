# Sprint Contract: Verifiable specs
**Change:** feat-verifiable-specs
**Date:** 2026-12-14
**Derived from:** specs/stories.md

## :catalog
Evaluated at: fa251ff
Evaluator: fresh isolated evaluator (medium tier) on history-free head and base exports, re-run after every behaviour-changing fix pass (17 in all). All six skills validate. `check-descriptions.sh`, `check-refs.sh`, `check-private.sh` (on a scratch `git init` copy) and `bash -n` pass. Script tests: `test-spec-coverage.sh` 579, `test-cross-review.sh` 111, `test-dev-state.sh`, `test-eval-export.sh` 12, `verify-change` `test-scripts.sh` 102, `test-check-refs.sh`, `test-install.sh` and `test-pr-evidence.sh` all pass. `openspec` 1.5.0 ran on scratch repositories only. The evaluator replayed the step 5 sequence, the setup CI step (with a vendored `tools/spec-coverage.py`) and the archive action, using a real JUnit writer and `tests/**/*.py` sources.
Cross-review: codex, 17 passes, not converged at fa251ff; pass 17's three findings deferred to #80 by the owner. Passes 16 and 17 were owner-authorised rounds past the 15-pass cap.

- [x] Story 1: `spec-writer.md` writes `specs/<capability>/spec.md` deltas with RFC 2119 wording and WHEN/THEN scenarios. Scenario IDs use a `[capability/slug]` heading prefix (accepted by `openspec validate --strict` 1.5.0) or an `ID:` line. Job stories go to the `proposal.md` Rationale, and `design.md` gets RFC-style headings. Every reader still accepts legacy `stories.md` folders.
- [x] Story 2: `merge` applies ADDED, MODIFIED, REMOVED and RENAMED, creates an absent capability and deletes an emptied one. It preflights every destination and refuses with exit 1, writing nothing. The archive needs a clean living-spec tree (ignored files included), then runs merge, staging, `openspec validate --specs` and rollback on failure, then `mkdir -p` and `git mv` in one commit. A legacy change skips the merge.
- [x] Story 3: test tokens are `<id>#<key>` with whole-token matching. `check` fails on a missing, skipped, errored or failing test, a stale or partial report set, an unknown or repeated token, a non-passing `status` or `result` (matched by local name), or a symlinked or non-JUnit report. Exit 2 means no evidence or a config problem. `[pending]` is scoped per layered change. The evaluator runs the uncached `clean`, test, `effective`, `check` sequence. The offline test covers every listed case.
- [x] Story 4: `playbook-setup.md` drafts `openspec/coverage.toml` and an `AGENTS.md` pointer, opens them as a draft PR, and contains its writes. The CI step offers fresh, uncached evidence plus `openspec validate --specs` and per-change validation of every non-legacy active change. It also covers agent-output test guidance, and cross-review change mode checks that each tagged test establishes its THEN.
- [x] Also update: both `openspec-issues.md`, `playbook-bug-fix.md`, `scope-brief.md`, and `lifecycle.md` Phase 2 step 2 (resume after the setup PR) and Phase 3 step 7.

Evaluator notes: a parameterized generator that drops one instance while another passes is not caught (known and accepted). Whether JVM runners carry `/` and `#` in testcase names is unverified. openspec 1.5.0 rejects requirements placed after a non-requirement `##` section, which the script tolerates.
