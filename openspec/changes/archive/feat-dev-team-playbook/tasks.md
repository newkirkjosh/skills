# Tasks: dev team playbook
**Change:** feat-dev-team-playbook
**Date:** 2026-11-29

## :catalog
- [ ] Copy `skills/team/SKILL.md`'s body to `skills/dev/references/playbook-team.md`, opening with its write scope and terminal report; copy `skills/team/references/{merge-gate,preflight,run-state}.md` to `skills/dev/references/team-{merge-gate,preflight,run-state}.md`; repoint links to the new names and to `dev`'s own references.
- [ ] Add route 2 (`/dev team …`) to `skills/dev/SKILL.md` Routing and renumber; a numbered re-invocation never matches it.
- [ ] Update `dev`'s invocation boundary: either `team` entry starts, re-invokes and merges.
- [ ] Update `AGENTS.md` Merge policy for both entries.
- [ ] Update `dev`'s description, `license:` and `metadata.upstream`; `README.md`'s `dev` row; new-side callers (`head-discipline.md`, `completion.md`, `host-adapters.md`, `lifecycle.md`).
- [ ] Leave `skills/team/` unchanged; note PR #59's dependency in the PR body.
