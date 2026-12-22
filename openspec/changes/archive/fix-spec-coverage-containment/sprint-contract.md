# Sprint contract: fix-spec-coverage-containment

## :catalog
- [x] `spec-coverage/retry-restarts-clean`: PASS (step 5(c) read; `test-coverage-containment.sh`)
- [x] `spec-coverage/restored-report-not-credited`: PASS (replay with the real script)
- [x] `spec-coverage/hardlinked-report-refused`: PASS (plain, glob and config entries: head exits 2, base exits 0; `test-spec-coverage.sh`)
- [x] `spec-coverage/single-link-report-unchanged`: PASS (head and base agree; `clean` unchanged)
- [x] `spec-coverage/ignored-new-capability-stops`: PASS (archive prose followed in scratch repositories: ignored, mixed, first archive, hostile git status settings)
- [x] `spec-coverage/tracked-archive-unchanged`: PASS (normal and first archive commit the living spec and the moved folder)
- [x] Also update: mirrored Archive text in `lifecycle.md`; `spec-coverage.py` docstring; no reference described `check`'s refusals: PASS
- [x] Catalog checks (agentskills validate, check-descriptions, check-refs, check-private, bash -n, script tests, openspec validate --strict): PASS

Evaluated at: 505b10bc50e2d47ea06b16146a3ff238b6f5a7b6
Cross-review: codex, 2 passes, converged at 505b10b
