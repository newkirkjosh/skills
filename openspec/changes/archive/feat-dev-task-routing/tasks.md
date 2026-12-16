# Tasks: Task-matched routing for dev's named playbooks
**Change:** feat-dev-task-routing
**Date:** 2026-12-15

## :catalog
- [ ] `SKILL.md` route 2: keep the keyword bullets; add the task-match step for `spec`, `review` and `discovery` with the show-and-confirm rule, the ambiguity rule and the invalid-target fallback; add `team` by task
- [ ] `SKILL.md`: rewrite the "Wording never matches any named playbook" paragraph and the closing "selected only by their name" line to match
- [ ] `SKILL.md` route 1: apply the interrupted-sync check to a task-matched request's target before its confirmation
- [ ] `references/playbook-team.md`: header; a read-only step 0 preview (set, order, dispositions; wait for the go-ahead; a plan request is not a go); replace step 2.3; a post-lock freeze (set never grows, dispositions never widen)
- [ ] `references/team-run-state.md`: the approved-queue log (changes with dispositions, go-ahead message, narrowings), written with the run lock, for reporting only; `team-merge-gate.md` gate 2: grant wording and the queue and disposition check from the supervisor's own copy
- [ ] `AGENTS.md` Merge policy: the grant sentence (P2), gates and reserved paths unchanged; Explicit invocation line and `README.md` where they cite `/dev team`
- [ ] `references/spec-writer.md`, `playbook-review.md`, `playbook-discovery.md`: replace "explicit use only / selected by that name only" with keyword or confirmed task match
- [ ] Check `references/arch-review.md`, `cross-review.md` and `dev-state.md` caller lines; change only what the new routing makes wrong
- [ ] Confirm `scripts/dev-state.py` and its tests encode no named-playbook routing; record the result
- [ ] Run the catalog checks in `AGENTS.md` Testing
