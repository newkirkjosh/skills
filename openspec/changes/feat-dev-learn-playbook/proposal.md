# Proposal: dev learn playbook
**Change:** feat-dev-learn-playbook
**Story group:** none (issue #58, owner-approved design, PR 2 of 5)
**Date:** 2026-11-29

## Scope
Copy the `learn` skill into `dev` as the `learn` playbook (`/dev learn …`, with its `note` and `review` modes) and its inbox reference, route it by name beside `/dev team` after the interrupted-sync check, and record its provenance.

## Rationale
`/dev` becomes the one front door for development work (#58). `learn` goes second because the global instructions' Skill Learnings section points at it, and that pointer can move (a separate dotfiles PR) only once the new files are on the default branch. The old skill stays, frozen, so a session that loaded it keeps working until every old skill retires together.

## Out of scope
Editing or deleting `skills/learn/`; the dotfiles and global CLAUDE.md; the private learning inbox; the other skills' moves; the retirement PR; `dev-state.py` (PR #59).
