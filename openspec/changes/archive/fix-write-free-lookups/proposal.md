# Proposal for Write-free worktree discovery

**Change:** fix-write-free-lookups
**Date:** 2026-12-26
**Story group:** none · [Issue 64 — Write-free worktree discovery](https://github.com/newkirkjosh/skills/issues/64)

## Scope

Cover lifecycle path lookup, status and the read-only state helper. Preserve the distinction between a branch and an attached checkout.

## Rationale

In a fresh fixture, `git worktree list --porcelain` changed no observed file. Worktrunk 0.85.1 listing wrote Git configuration, an object and seven cache files. The state helper also created seven cache files with real Worktrunk.

## Out of scope

Worktree creation, authorized lifecycle mutations, optional refinements to switch bookkeeping and mirror-fetch upstream advice.
