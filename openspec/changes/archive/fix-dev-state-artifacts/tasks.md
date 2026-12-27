# Tasks for File evidence in committed changes

**Change:** fix-dev-state-artifacts
**Date:** 2026-12-26

## :catalog

- [x] Add the controlled fixtures to `test-dev-state.py` and `test-dev-state-real.py`.
- [x] Guard ref reads in `dev-state.py` and update the Git stub for object types.
- [x] Verify [dev-state/proposal-tree] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [dev-state/proposal-blob] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [dev-state/inherited-tree] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [dev-state/archived-tree] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Run the catalog checks and strict OpenSpec validation. Record missing or skipped evidence as incomplete.

## Evidence

Run 2026-12-26 on the uncommitted checkout over ce81c6e.

- `bash skills/dev/scripts/test-dev-state.sh`: 107 passed with stubs, 185 passed with real Git, exit 0. The stub's `show` was then changed to succeed on trees, and the stubbed suite rerun: 107 passed.
- Red control, blob check replaced by the old `git show` read: the stubbed suite failed both proposal-directory cases (active, archived), the real suite failed both of those and the inherited-directory case.
- [dev-state/proposal-tree] Directory and absent proposal both give `unresolved` / `Reconstruct change folder`. Stubbed and real Git.
- [dev-state/proposal-blob] `change` / `Reconstruct Scope Brief`. Stubbed and real Git.
- [dev-state/inherited-tree] Base and branch hold different children under `proposal.md/`; result equals the pair with no proposal (`Reconstruct change folder`), refs unchanged. Real Git only. Both fixtures carry a brief so the folder is verified and only the ownership comparison decides.
- [dev-state/archived-tree] Same three controls under `archive/`. Stubbed and real Git.
- Design presence check is unchanged; the existing design.md-directory test passes.
- `openspec validate fix-dev-state-artifacts --strict`: valid (run with node 24.15.0).

Gaps in this run (catalog checks were completed later, below): ran `agentskills validate skills/dev`, `check-descriptions.sh`, `check-refs.sh`, `check-private.sh`, `git diff --check`, `test-task-routing.sh` (53 passed) and `test-coverage-containment.sh` (25 passed). Not run: other skills' validation and other script tests, whose files other workers were editing, and no live `dev` session.

Independent review by a separate read-only Sonnet session with real Git: all four scenarios pass, including submodule and SHA-256 controls, with no blocking findings. A committed symlink at an artifact path still counts as a blob, as before. The full catalog checks then passed.

Codex cross-review, pass 1: a failed `ls-tree` read as an empty folder and could grant ownership, and the blob check and the content read resolved the ref separately. A failed read is now unavailable evidence, content is read by the listed object ID, and a submodule at the design path no longer counts as a design. Tests P8, P9 and P10 fail with the earlier helper.
