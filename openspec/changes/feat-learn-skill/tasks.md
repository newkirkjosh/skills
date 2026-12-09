# Tasks: Standalone learn skill
**Change:** feat-learn-skill
**Date:** 2026-12-08

## :catalog
- [ ] Check `learn` against the reserved command names (https://code.claude.com/docs/en/commands).
- [ ] Create `skills/learn/SKILL.md` from `playbook-learn.md` (write scope, mode table, Steps 1-7, note mode, example, gotchas) with `/learn` mode names, `references/review.md` (review mode), `references/inbox.md` (moved `learn-inbox.md`) and `LICENSE.txt`; frontmatter `license:` and `metadata.upstream`.
- [ ] Add to `learn`: a calling workflow gets note mode only; the called-note rules (no questions, one record per lesson statement, once per event); its authority ends at its report.
- [ ] Delete `skills/dev/references/playbook-learn.md`; replace `learn-inbox.md` with the two-line stub.
- [ ] `skills/dev/SKILL.md`: description, `license:`, `metadata.upstream`, Invocation boundary, Roles, Worktrees exceptions, Routing routes 1 and 2 (the `/dev learn` pointer stop) and the closing wording line.
- [ ] `lifecycle.md`: "Lessons at handoff", pointed to from Phase 5 and Phase 6; the lifecycle write scope (and `playbook-change.md`, `playbook-bug-fix.md`, `playbook-pickup.md` where theirs would exclude the record).
- [ ] `playbook-team.md`: write scope, worker prompt (state lessons in the handoff, no `learn`, no inbox), step 6 call.
- [ ] `cross-review.md` callers line; `README.md` table row and license paragraph.
- [ ] `grep -rnE 'dev learn|playbook-learn|learn-inbox'` outside `openspec/` returns only the pointer stop and the stub; run the catalog checks in `AGENTS.md` Testing.
- [ ] Replay in a real session: `/learn` mode selection, a called note with no lesson, with a lesson already recorded, with a refused inbox, and a coordinator stating a lesson (isolated fixtures, never the private inbox).
