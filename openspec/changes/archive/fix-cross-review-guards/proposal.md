# Proposal for Review isolation and final status

**Change:** fix-cross-review-guards
**Date:** 2026-12-26
**Story group:** none · [Issue 67 — Review isolation and final status](https://github.com/newkirkjosh/skills/issues/67)

## Scope

Prevent reviewer hooks from modifying the checkout and require positive evidence of a clean final worktree.

## Rationale

A failed final Git status returned `STATUS=COMPLETED` and exit 0. A simulated reviewer write reached disk before the runner detected it. Actual hook execution remains unverified.

## Out of scope

Restoring the retired standalone runner, changing merge authority or weakening existing tool limits.
