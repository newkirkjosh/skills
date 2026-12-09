# Sprint Contract: Standalone learn skill
**Change:** feat-learn-skill
**Date:** 2026-12-08
**Derived from:** specs/stories.md

## :catalog
Evaluated at: e10f40faea0f8edc9634519862c335f06338ec24
Evaluator: fresh isolated evaluator (medium tier) on history-free head and base exports. All six skills validate; `check-descriptions.sh`, `check-refs.sh`, `bash -n` and `check-private.sh` (on a git-indexed copy) pass; cross-review 111/0, dev-state 176/0, eval-export 12/0, check-refs, install and pr-evidence tests pass; the `verify-change` suite was not rerun there because that skill is identical to the base. Agent behaviour was checked by replay and trace of the delivered text against a disposable inbox. VERDICT: PASS.

Earlier runs: at aaf627b FAIL on two items (the mid-sync guard lost in the move, and a team story broader than the approved design), fixed in 084391e; at 084391e PASS (every script test, `verify-change` 102/0), before the review fixes in e10f40f.

Coordinator's own check, not the evaluator's: two read-only Claude sessions on the worktree copy gave the `/dev learn` pointer with nothing loaded or written, and ran a workflow's `review` request as note mode only. No live `dev` or `team` handoff has recorded a lesson; that needs the skill installed after merge.

- [x] Story 1: `skills/learn/` is explicit-use and valid with its three modes, keeps the old write scope, steps, inbox format and status rules, and carries the fx/skills notice and pin; `dev` has no `learn` playbook, route, role or worktree exception; the old record path is a two-line stub; `/dev learn` writes nothing and points to `/learn`.
- [x] Story 2: a lifecycle handoff records uncaptured lessons through `learn` in note mode after the result and statements are given; none means nothing is loaded; failed writes change no outcome; recorded events are not rewritten; no lesson text leaves the inbox, supervisor and user.
- [x] Story 3: a coordinator only states its own lessons above `TEAM:`; the supervisor repeats and records them; no capture step blocks or holds a change.
- [x] Story 4: a calling workflow gets note mode only, and `learn`'s rules end at its report.
- [x] Also update: `dev/SKILL.md`, `cross-review.md` callers line, `README.md`, license and pin, name greps; no fixture lists skills; `learn` is not a reserved command name.

Cross-review: codex, 2 pass(es), converged at e10f40f
