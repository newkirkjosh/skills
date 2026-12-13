# Sprint Contract: Verifiable specs
**Change:** feat-verifiable-specs
**Date:** 2026-12-13
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 3e68d0530577d17e7dae92eeedd3bd63836fea56
Evaluator: fresh isolated evaluator (medium tier) on history-free head and base exports, after a fix pass and a replay-driven fix. All six skills validate; `check-descriptions.sh`, `check-refs.sh`, `check-private.sh` (scratch `git init` copy) pass; `bash -n` clean; `test-spec-coverage.sh` 114, `test-cross-review.sh` 111, `test-dev-state.sh` 176, `test-eval-export.sh` 12, `verify-change` `test-scripts.sh` 102, `test-check-refs.sh`, `test-install.sh`, `test-pr-evidence.sh` pass. `openspec` 1.5.0 run on scratch repositories, one with a legacy `stories.md` folder active beside a capability-delta folder; the evaluator ran the Phase 3 coverage sequence there end to end with a real JUnit writer.
Coordinator replay (isolated subagent following the worktree's `dev` files on a scratch repository): `/dev spec` produced a capability delta that `openspec validate --strict` accepted, `effective` and `merge` succeeded on it; a stories-only folder went through pickup to the point before the test author. The replay found that `openspec validate --all` rejects any active legacy folder ("Change must have at least one delta"), which blocked archiving one; fixed in 3e68d05 (`--specs` at archive, per-change at spec time and in the CI step).

- [x] Story 1: `spec-writer.md` writes `specs/<capability>/spec.md` deltas with RFC 2119 wording and WHEN/THEN scenarios; `[capability/slug]` heading prefix (accepted by `openspec validate --strict` 1.5.0) or `ID:` line, both read by the script; job stories to `proposal.md` Rationale; RFC-style `design.md` headings with the bounded note kept; stories-only folders accepted by every reader
- [x] Story 2: `merge` applies ADDED/MODIFIED/REMOVED/RENAMED, creates an absent capability; archive runs `merge` then `git mv` in one commit; every refusal exits 1 and writes nothing; archive path unchanged
- [x] Story 2: `openspec validate --specs --strict --no-interactive` passes after a merge that creates a capability (observed on 1.5.0); skip wording present when the CLI is absent
- [x] Story 3: test tokens in `test-author.md`; `effective` and `merge` share code; `check` fails on every listed condition with exit 1, exit 2 for no evidence; whole-token grammar; evaluator and lifecycle map exit codes to FAIL/INCOMPLETE and suggest the setup draft PR; offline test covers every listed case (114/114)
- [x] Story 4: `playbook-setup.md` audits and drafts `openspec/coverage.toml` with an `AGENTS.md` pointer and a draft PR on approval; CI step offers `validate --specs` plus per-change validation instead of `--all` (a superset of what `--all` checks for delta folders); agent-output test guidance; cross-review change mode checks each tagged test establishes its THEN
- [x] Also update: both `openspec-issues.md`, `playbook-bug-fix.md`, `scope-brief.md`, `lifecycle.md` Phase 3 step 7

Evaluator notes: `playbook-pickup.md` changed outside the brief's file list (one legacy-folder acceptance sentence, within Story 1); `lifecycle.md` Phase 4 step 4 writes `scripts/spec-coverage.py` where `spec-writer.md` writes `<dev>/scripts/spec-coverage.py`, which only resolves from this catalog's root.
