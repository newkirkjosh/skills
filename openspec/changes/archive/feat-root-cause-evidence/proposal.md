# Proposal: Require evidence for a bug-fix root cause
**Change:** feat-root-cause-evidence
**Story group:** none (user request after a misattributed failure outside `dev`)
**Date:** 2026-12-13

## Scope
The bug-fix playbook says what an established root cause is: the failing source has been read and the other plausible sources ruled out, each with evidence. A partial match is a hypothesis, and the bug-fix `design.md` records the evidence and the alternatives ruled out.

## Rationale
The playbook required the root cause to be "established" without saying what counts, so the first cause that fits could pass and travel into `design.md`, the issue and every later role. An agent outside `dev` blamed the wrong package build this way.

## Out of scope
- The review, evaluator and investigation references.
- The user's global instructions (a separate repository).
- A general evidence rule in `SKILL.md`.
