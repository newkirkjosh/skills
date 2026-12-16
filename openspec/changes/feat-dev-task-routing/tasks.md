# Tasks: Task-matched routing for dev's named playbooks
**Change:** feat-dev-task-routing
**Date:** 2026-12-15

## :catalog
- [ ] `SKILL.md` route 2: keep the keyword bullets; add the task-match step for `spec`, `review` and `discovery` with the show-and-confirm rule, the ambiguity rule and the invalid-target fallback; keep `team` keyword-only
- [ ] `SKILL.md`: rewrite the "Wording never matches any named playbook" paragraph and the closing "selected only by their name" line to match
- [ ] `SKILL.md` route 1: apply the interrupted-sync check to a task-matched request's target before its confirmation
- [ ] `references/spec-writer.md`, `playbook-review.md`, `playbook-discovery.md`: replace "explicit use only / selected by that name only" with keyword or confirmed task match
- [ ] Check `references/arch-review.md`, `cross-review.md` and `dev-state.md` caller lines; change only what the new routing makes wrong
- [ ] Confirm `scripts/dev-state.py` and its tests encode no named-playbook routing; record the result
- [ ] Run the catalog checks in `AGENTS.md` Testing
