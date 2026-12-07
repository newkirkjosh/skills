# Proposal: dev cross-review
**Change:** feat-dev-cross-review
**Story group:** none (issue #58, owner-approved design, PR 4 of 5)
**Date:** 2026-12-04

## Scope
Copy the `cross-review` skill into `dev`: its rules as `references/cross-review.md`, a `/dev review …` playbook for a direct request, its four references with a `cross-review-` prefix, and its runner and regression suite into `dev`'s `scripts/`. Repoint every new-side caller and both `team` preflights at `dev`'s runner, and reserve both runner copies and both suites in the Merge policy.

## Rationale
`/dev` becomes the one front door for development work (#58). `cross-review` goes last because it moves a runner the Merge policy reserves. The old skill stays, frozen, so a session that loaded it keeps working until every old skill retires together.

## Out of scope
Editing or deleting any old folder beyond `skills/team/references/preflight.md`'s runner path; `skills/github/` pointers; runner behaviour; the retirement PR.
