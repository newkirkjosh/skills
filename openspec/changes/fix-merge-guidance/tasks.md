# Tasks for Caller-specific merge guidance

**Change:** fix-merge-guidance
**Date:** 2026-12-26

## :catalog

- [x] Add offline caller simulations for both GitHub entry points (command replay in the test; blind inputs and scoring under `skills/github/scripts/replay/`).
- [x] Remove the merge-queue exception and require a verified non-queue base for a direct merge.
- [x] Replay committed cases 01, 03, 07 and 08 with fresh sessions and score them.
- [ ] Replay the remaining cases (02, 04, 05, 06, 09) with fresh sessions.
- [x] Scope both command passages and link them to the existing team gate.
- [x] Verify [merge-guidance/team-transport] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [merge-guidance/team-refusal] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [merge-guidance/direct-request] using the fixture in `design.md`. Record the run, observed result and any gap. (Case 03, after the queue check was added.)
- [x] Verify [merge-guidance/queued-target] using cases 07 and 08.
- [x] Verify [merge-guidance/evidence-only] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Run the catalog checks and strict OpenSpec validation. Record missing or skipped evidence as incomplete.
