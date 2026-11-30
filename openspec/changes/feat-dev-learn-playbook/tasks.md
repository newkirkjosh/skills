# Tasks: dev learn playbook
**Change:** feat-dev-learn-playbook
**Date:** 2026-11-29

## :catalog
- [ ] Copy `skills/learn/SKILL.md`'s body to `skills/dev/references/playbook-learn.md`, opening with its write scope and terminal report; copy `skills/learn/references/inbox.md` to `skills/dev/references/learn-inbox.md`; repoint links to the new names and the mode names to `/dev learn note` and `/dev learn review`.
- [ ] Extend route 2 of `skills/dev/SKILL.md` Routing to the named `learn` playbook (`/dev learn …`, `note`, `review`), without renumbering; wording and numbered `team` re-invocations never match it; route 1 has nothing to check for it.
- [ ] Scope Roles and Worktrees so the `learn` playbook is not a coordinator run and keeps its own worktree step.
- [ ] Update `dev`'s description, `license:` and `metadata.upstream`; `README.md`'s `dev` row.
- [ ] Leave `skills/learn/` unchanged; say in the PR body that no route was renumbered (PR #59).
