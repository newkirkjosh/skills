# Sprint Contract: Standalone learn skill
**Change:** feat-learn-skill
**Date:** 2026-12-08
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 084391e5149617fd3a3b7fd031292a5156f09674
Evaluator: fresh isolated evaluator (medium tier) on history-free head and base exports. All six skills validate; `check-descriptions.sh`, `check-refs.sh`, `bash -n` and `check-private.sh --all` (on a git-indexed copy) pass; every script test exits 0 (cross-review 111/0, dev-state 176/0, eval-export 12/0, verify-change 102/0). Agent behaviour was checked by replay of the delivered text against a disposable inbox; no live `dev`, `team` or `learn` run. VERDICT: PASS.

An earlier evaluator run at aaf627b failed two items (the mid-sync guard lost in the move, and a team story broader than the approved design); both were fixed in 084391e.

- [x] Story 1: `skills/learn/` is explicit-use and valid with its three modes, keeps the old write scope, steps, inbox format and status rules, and carries the fx/skills notice and pin; `dev` has no `learn` playbook, route, role or worktree exception; the old record path is a two-line stub; `/dev learn` writes nothing and points to `/learn`.
- [x] Story 2: a lifecycle handoff records uncaptured lessons through `learn` in note mode after the result and statements are given; none means nothing is loaded; failed writes change no outcome; recorded events are not rewritten; no lesson text leaves the inbox, supervisor and user.
- [x] Story 3: a coordinator only states its own lessons above `TEAM:`; the supervisor repeats and records them; no capture step blocks or holds a change.
- [x] Story 4: a calling workflow gets note mode only, and `learn`'s rules end at its report.
- [x] Also update: `dev/SKILL.md`, `cross-review.md` callers line, `README.md`, license and pin, name greps; no fixture lists skills; `learn` is not a reserved command name.
