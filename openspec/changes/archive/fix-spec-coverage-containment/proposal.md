# Proposal: Close the last spec-coverage containment gaps
**Change:** fix-spec-coverage-containment
**Story group:** none (issue #80: close the last spec-coverage containment gaps)
**Date:** 2026-12-21

## Scope
Three ways project-controlled content could make the coverage gate credit an unexecuted test, or make an archive commit miss a living-spec file, are closed: a forced retry after a cached run restarts from `clean`; `check` refuses a hard-linked report; the archive action verifies that every file `merge` wrote was staged.

## Rationale
The verifiable-specs change shipped with these three findings deferred from its last cross-review pass. Each is reproducible: a hard-linked report to a passing fixture under `openspec/` exits 0; a new capability under an ignore rule passes the clean-tree guard, is written by `merge`, and `git add -- openspec/specs` exits 0 staging nothing.

## Out of scope
- Any other `spec-coverage.py` behaviour.
- Hard links in `clean`.
