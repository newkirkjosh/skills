# Tasks for Development workflow migration audit

**Change:** chore-reconcile-dev-routing
**Date:** 2026-12-26

## :catalog

- [x] Verify [dev-routing/final-only-handoff] with a final-message-only host fixture and record the response and side effects.

- [x] Reconcile the archived decisions and any external follow-up before proposing issue disposition.
- [x] Run catalog inventory checks and replay the existing team approval and lost-queue scenarios. Preserve the current merge policy.
- [x] Add regression coverage only where current checks lack observable evidence.
- [x] Verify [dev-routing/workflow-inventory] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [dev-routing/standalone-helpers] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [dev-routing/learn-handoff] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Run the catalog checks and strict OpenSpec validation. Record missing or skipped evidence as incomplete.

Behaviour tasks are ticked on a self-replay; its limits are in `evidence.md`.
