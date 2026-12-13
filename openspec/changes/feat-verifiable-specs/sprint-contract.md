# Sprint Contract: Verifiable specs
**Change:** feat-verifiable-specs
**Date:** 2026-12-13
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 089fb181770e087b0076cee7bb172c63f8310b74
Evaluator: fresh isolated evaluator (medium tier) on history-free head and base exports. All six skills validate; `check-descriptions.sh`, `check-refs.sh` pass; `bash -n` clean; `test-check-refs.sh`, `test-install.sh`, `test-cross-review.sh` (111) and `test-spec-coverage.sh` (85) pass. `check-private.sh` not run (export has no git metadata); `test-dev-state.sh` not run to completion (over 120s; untouched by this change). `openspec` 1.5.0 run on scratch repositories.

- [x] Story 1: `spec-writer.md` writes `specs/<capability>/spec.md` deltas with RFC 2119 wording and WHEN/THEN scenarios; IDs as a `[capability/slug]` heading prefix (accepted by `openspec validate --strict` 1.5.0) or an `ID:` line, both read by the script; job stories to `proposal.md` Rationale; RFC-style `design.md` headings with the bounded note kept; stories-only folders accepted by every touched reader (read, not replayed live)
- [x] Story 2: `merge` applies ADDED/MODIFIED/REMOVED/RENAMED, creates an absent capability, leaves the change folder; archive runs `merge` then `git mv` in one commit; every refusal exits 1 and writes nothing; archive path unchanged
- [ ] Story 2: `openspec validate --all --strict --no-interactive` passes after a merge — FAIL: a merge that creates a capability writes `## Purpose` / `TBD`, which strict validation rejects ("Purpose section is too brief"), so the first archive of any new capability stops
- [x] Story 3: test tokens in `test-author.md`; `effective` and `merge` share code; `check` fails on every listed condition with exit 1, and exit 2 for no evidence; whole-token grammar; evaluator and lifecycle map exit codes to FAIL/INCOMPLETE and suggest the setup draft PR; offline test covers every listed case (85/85)
- [x] Story 4: `playbook-setup.md` audits and drafts `openspec/coverage.toml` with an `AGENTS.md` pointer and a draft PR on approval, CI step offered; agent-output test guidance; cross-review change mode checks each tagged test establishes its THEN
- [x] Also update: both `openspec-issues.md`, `playbook-bug-fix.md`, `scope-brief.md`, `lifecycle.md` Phase 3 step 7

Evaluator observations carried into the fix pass: the suggested CI `check --spec openspec/specs` fails before archive on tokens for scenarios that exist only in active change deltas; `check --spec <missing dir>` exits 0 with "0 scenarios".
