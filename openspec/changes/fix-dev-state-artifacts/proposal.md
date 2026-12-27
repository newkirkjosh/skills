# Proposal for File evidence in committed changes

**Change:** fix-dev-state-artifacts
**Date:** 2026-12-26
**Story group:** none · [Issue 65 — File evidence in committed changes](https://github.com/newkirkjosh/skills/issues/65)

## Scope

Apply the same artifact presence rule to a committed directory and a directory in a checkout.

## Rationale

With identical tasks, the real Git fixture routed a directory named `proposal.md` exactly like a proposal file. Omitting the path chose a different step.

## Out of scope

Redesigning pickup precedence, parsing artifact contents or defining a new symlink policy.
