# Tasks: retire the old workflow skills
**Change:** feat-dev-retire-old-skills
**Date:** 2026-12-06

## :catalog
- [ ] `git rm -r` `skills/team`, `skills/learn`, `skills/discovery`, `skills/spec-writer`, `skills/arch-review`, `skills/cross-review`.
- [ ] Update `AGENTS.md`'s Explicit invocation example and Merge policy (one `team` entry; reserve only the `dev` runner and suite).
- [ ] Update `README.md` (table rows, `dev` row, explicit-use paragraph, license line) and `REVIEW.md`'s workflow example.
- [ ] Repoint `skills/github/` (`SKILL.md`, `references/pr-evidence.md`, `references/pull-requests.md`).
- [ ] Remove the overlap wording in `skills/dev/` (`SKILL.md`, `completion.md`, `head-discipline.md`, `team-merge-gate.md`) and define `team` once.
- [ ] Search the whole repository outside `openspec/` for each old name and settle every hit.
