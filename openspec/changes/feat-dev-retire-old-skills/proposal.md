# Proposal: retire the old workflow skills
**Change:** feat-dev-retire-old-skills
**Story group:** none (issue #58, owner-approved design, PR 5 of 5)
**Date:** 2026-12-06

## Scope
Delete `skills/team`, `skills/learn`, `skills/discovery`, `skills/spec-writer`, `skills/arch-review` and `skills/cross-review`, whose content now lives in `dev`, and repoint everything that still names one of them.

## Rationale
`/dev` becomes the one front door for development work (#58). The design retires every old folder in one PR so no old caller is left pointing at a removed dependency.

## Out of scope
Archived change folders; any behaviour change in `dev`; the runner and merge evidence scripts; running `scripts/install.sh`; the owner's files outside this repository.
