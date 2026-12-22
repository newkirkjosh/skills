# Tasks: Close the last spec-coverage containment gaps
**Change:** fix-spec-coverage-containment
**Date:** 2026-12-21

## :catalog
- [x] `references/evaluator.md` step 5(c): every retry restarts from (a) `clean` and (b) a fresh time, used in (e)
- [x] `scripts/spec-coverage.py`: `check` refuses a report with more than one hard link before parsing (exit 2, naming it); update its docstrings and usage text
- [x] `scripts/test-spec-coverage.sh`: offline cases for a hard-linked report (refused) and a single-link report (unchanged)
- [x] `references/spec-writer.md` Archive action and `references/lifecycle.md` Phase 4 step 4: post-staging ignored/untracked check, restore and stop
- [x] Scratch-repo replays of findings 1 and 3 against the new prose
- [x] Run the catalog checks in `AGENTS.md` Testing
