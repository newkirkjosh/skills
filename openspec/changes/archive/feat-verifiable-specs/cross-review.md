# Cross-review: feat-verifiable-specs

Reviewer: codex, 17 passes. Final pass (17) at fa251ff, not converged; its three findings are deferred to #80 by the owner. Earlier passes' findings (F1–F68) were each fixed and re-verified by the next pass.

## Pass 17 findings


- [P1] Clean reports again before retrying a cached test run — skills/dev/references/evaluator.md:21-21
  Step 5(c) permits a forced retry after detecting cached results without repeating (a) and (b). A cached invocation can restore a passing XML report with a fresh modification time; if the forced retry runs other tests but no longer discovers that report's test class, the restored XML remains. `spec-coverage.py:895–912` accepts it against the original timestamp, and lines 1049–1058 credit its token. Restart the clean-and-timestamp sequence before every retry so a test that never executed cannot satisfy Story 3.

- [P1] Reject hard-linked reports that alias passing fixtures — skills/dev/scripts/spec-coverage.py:684-691
  The symlink refusal still permits a hard link to a passing JUnit fixture. If the test command creates `reports/results.xml` as a hard link to a fresh `openspec/` fixture, `link_component` finds no symlink, `realpath` preserves the distinct report pathname, and lines 895–912 accept the fixture's timestamp and XML. The tagged test receives credit without running. Reject multiply linked report files before parsing them, as the merge path already does for destination specs.

- [P1] Check ignore rules for newly created living specs before archive — skills/dev/references/spec-writer.md:74-74
  The clean-tree guard covers existing ignored files but not an absent destination matched by an ignore rule. For example, with an existing tracked capability and `openspec/specs/new-cap/` ignored, the guard prints nothing, `merge` creates `new-cap/spec.md`, and `git add -- openspec/specs` silently omits that file while staging other tracked changes. Validation sees the file on disk, but the archive commit loses the new capability; rollback also leaves it behind. Preflight the intended new destinations against Git's ignore rules and stop before writing, or explicitly stage and verify every merge output. The same sequence appears in `lifecycle.md:76`.
The coverage gate can still credit unexecuted tests through cached retry artifacts or hard-linked fixtures. The archive procedure can also omit newly generated living specs from its commit when Git ignores their destinations.


