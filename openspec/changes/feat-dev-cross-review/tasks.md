# Tasks: dev cross-review
**Change:** feat-dev-cross-review
**Date:** 2026-12-04

## :catalog
- [ ] Copy `skills/cross-review/SKILL.md`'s body to `skills/dev/references/cross-review.md`, stating its callers; repoint its reference and script paths to `dev`'s (`cross-review-*.md`, `scripts/cross-review.sh` from `dev`'s real directory).
- [ ] Copy `skills/cross-review/references/{review-continuity,codex,claude,coderabbit}.md` to `skills/dev/references/cross-review-{…}.md`, repointing internal pointers.
- [ ] Copy `skills/cross-review/scripts/{cross-review,test-cross-review}.sh` byte-for-byte to `skills/dev/scripts/`.
- [ ] Write `skills/dev/references/playbook-review.md`: write scope and terminal report first, not a coordinator run, follows `cross-review.md`.
- [ ] Extend route 2 of `skills/dev/SKILL.md` to `/dev review …` (name only, no renumbering); route 1's checks for a change-mode review of a change; Roles; the description.
- [ ] Repoint `lifecycle.md`, `completion.md`, `host-adapters.md`, `dev-state.md`, `playbook-discovery.md`, `playbook-learn.md`, `team-preflight.md`, and `skills/team/references/preflight.md`'s runner path.
- [ ] Update `AGENTS.md`'s Merge policy (both runners and suites), `README.md`'s `dev` row, `dev`'s `license:` and `metadata.upstream`.
- [ ] Leave every other old folder unchanged.
