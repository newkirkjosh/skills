# Tasks for Coverage failure diagnostics

**Change:** fix-evaluator-diagnostics
**Date:** 2026-12-26

## :catalog

- [x] Capture checker outputs for the input variants before editing the evaluator.
- [x] Update the exit handling in step 5.
- [x] Add response-level regression cases (inputs and scoring under `skills/dev/scripts/replay/evaluator-diagnostics/`).
- [x] Resolve the `--spec` location conflict between `evaluator.md` and `spec-coverage.py` (the instructions now ask for an absolute scratch path; the checker is unchanged).
- [x] Replay one committed case per scenario (01, 03, 06, 07) with fresh evaluators and score them.
- [ ] Replay the remaining variants (02, 04, 05) with fresh evaluators.
- [x] Verify [spec-coverage/report-link-diagnostic] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [spec-coverage/configured-run-incomplete] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [spec-coverage/setup-needed] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [spec-coverage/failed-assertion] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Run the catalog checks and strict OpenSpec validation. Record missing or skipped evidence as incomplete.
