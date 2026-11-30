# Proposal: dev team playbook
**Change:** feat-dev-team-playbook
**Story group:** none (issue #58, owner-approved design, PR 1 of 5)
**Date:** 2026-11-29

## Scope
Copy the `team` skill into `dev` as the `team` playbook (`/dev team …`) with its merge gate, preflight and run-state references, route it by name ahead of every other `dev` route except the interrupted-sync check, and make both `team` entries merge-capable in `dev`'s invocation boundary and the repository's Merge policy for the overlap.

## Rationale
`/dev` becomes the one front door for development work (#58). `team` goes first because it is the reported case and touches the Merge policy. The old skill stays, frozen, so a session that loaded it keeps working until every old skill retires together.

## Out of scope
Editing or deleting `skills/team/`; the other skills' moves; the retirement and dotfiles PRs; `dev-state.py` (PR #59).
