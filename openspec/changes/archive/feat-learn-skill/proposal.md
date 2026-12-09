# Proposal: Standalone learn skill
**Change:** feat-learn-skill
**Story group:** none (owner's request: `/learn` as its own skill, called at the end of a workflow)
**Date:** 2026-12-08

## Scope
Move the `learn` playbook and its inbox rules out of `dev` into `skills/learn/`, remove the `/dev learn` route, and have `dev`'s lifecycle and `team` handoffs call `learn` in note mode for corrections the run showed.

## Rationale
Learning is not a `dev` playbook: the owner wants to name it directly and have workflows run it as their last step, so corrections are captured without being asked for. This reverses part of #58 on purpose.

## Out of scope
- The signing and cross-review recurrence lessons (change `fix-dev-signing-and-recurrence`).
- The global CLAUDE.md Skill Learnings section (dotfiles PR after merge).
- Running `scripts/install.sh` (owner, after merge).
- Capture at other stops (a failed evaluation, an unconverged review, a design approval).
- Any change to how the default and review modes decide or apply a lesson.
