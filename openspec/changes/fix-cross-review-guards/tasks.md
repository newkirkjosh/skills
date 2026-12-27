# Tasks for Review isolation and final status

**Change:** fix-cross-review-guards
**Date:** 2026-12-26

## :catalog

- [x] Extend the existing offline `test-cross-review.sh` with launch and final-status controls.
- [x] Verify isolated hook behavior before selecting a supported guard. Record unavailable host evidence explicitly.
- [x] Update the surviving runner and its documentation. Leave merge policy unchanged.
- [x] Verify [cross-review/status-unavailable] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [cross-review/hook-isolation] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [cross-review/dirty-review] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [cross-review/clean-review] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Run the catalog checks and strict OpenSpec validation. Record missing or skipped evidence as incomplete.
