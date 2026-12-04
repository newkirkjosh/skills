# Proposal: dev discovery, spec and arch-review
**Change:** feat-dev-discovery-spec-arch
**Story group:** none (issue #58, owner-approved design, PR 3 of 5)
**Date:** 2026-11-30

## Scope
Copy `discovery`, `spec-writer` and `arch-review` into `dev`: the `discovery` playbook (`/dev discovery …`), `spec-writer.md` (loaded by `change` and `bug-fix`, and reached directly by `/dev spec <feat-name>` for artifacts only) and `arch-review.md` (loaded for an architectural change's design and by `investigation` for a structure question). Route both new playbooks by name beside `/dev team` and `/dev learn`, after the interrupted-sync check, and repoint every new-side caller.

## Rationale
`/dev` becomes the one front door for development work (#58). These three go together because they call each other (`spec-writer` → `arch-review`, `discovery` → `arch-review`), so moving them at once leaves no new-side caller pointing at an old skill. The old skills stay, frozen, until every old skill retires together.

## Out of scope
Editing or deleting `skills/discovery/`, `skills/spec-writer/`, `skills/arch-review/`; moving `cross-review` (discovery keeps calling the `cross-review` skill until PR 4); the retirement PR; `dev-state.py` (PR #59); rewriting the copied procedures; license or upstream changes (none of the three is adapted from an upstream).
