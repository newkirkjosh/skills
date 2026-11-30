# Sprint Contract: Dev state
**Change:** feat-dev-state
**Date:** 2026-11-27
**Derived from:** specs/stories.md

## :catalog
- [x] Feat-name, branch, PR number and PR URL inputs resolve the change, including an archived folder on the default ref.
- [x] A folder counts only with `scope-brief.md`, or `proposal.md` plus `tasks.md`; an unrelated directory counts as missing and is preserved.
- [x] Another change's branch never claims this change: shared-prefix siblings, undeclared suffixes, inherited archives and fork PRs.
- [x] A recorded `Playbook:` wins over the branch prefix in both directions.
- [x] The prefix fallback applies only to a verified folder without a recorded field; without a verified folder the playbook stays unresolved.
- [x] An unsupported, blank, multiword or conflicting playbook stops nonzero with no step.
- [x] Entry rows 1–15 select the right entry, first match wins.
- [x] "The layer" is the first with an open sub-issue; layers sharing one issue act as one unit.
- [x] A merged PR on any branch of the change selects Phase 6 close-out for that branch's own layer.
- [x] An interrupted sync preempts everything, including a re-evaluation request.
- [x] A re-evaluation request at the matching head selects a fresh Phase 3 ahead of sync and handoff; a wrong head reports head mismatch.
- [x] A sync request precedes handoff and the table and rejects a changed PR or local head, a merged or retargeted PR and a dirty worktree, never recreating a worktree.
- [x] `handoff.md` preempts the table; an earlier layer's stale handoff does not.
- [x] Unavailable or ambiguous gh, PR or tracker evidence exits nonzero with no fabricated step.
- [x] Bad options are rejected.
- [x] The helper issues no lifecycle writes: repository files, refs, index and worktrees are unchanged.
- [x] Offline fixtures stub git, gh and wt and reject writes.
- [x] Dev usage documentation covers the CLI.
- [x] CI runs the offline shell tests.

Not a contract item: the evaluator's stricter "nothing under `.git` changes" reading. `wt list` writes worktrunk's own cache and default-branch setting; the Scope Brief excludes lifecycle writes only, and `dev`'s own status read makes the same call. Documented in `references/dev-state.md`.

Evaluated at: 468a9f8f6eaadc23b4a59aae4dadaddb12012fa2
Evaluator: eval_resume_nov29, fresh history-free head/base exports, PASS: 96 mocked and 148 real-Git cases; all catalog shell suites, validators, references and syntax passed. Independent legacy-fallback and conflicting-field CLI observations preserved snapshots.

Latest delta: U1 regression and fix at 947a26e7acea61237662356ef53ddfd74b8660df follow that evaluation. The implementer ran 96 mocked plus 152 real-Git cases successfully, including four U1 regressions and no-marker controls. The fresh evaluate_u1 run has no available terminal result; the evaluation gate for this behavioral delta is unmet. Checked items above describe the recorded evaluator head, not a PASS for the latest delta.

Cross-review: unavailable: Codex round 3 pass 5 attempt and Claude review of the latest Codex-authored delta both hit usage limits. Last completed pass 4 at 468a9f8 was not converged (U1). No review or merge gate is waived.
