# cross-review Specification

## Purpose
The guarantees a cross-model review runner provides about checkout isolation and its completion signal.

## Requirements

### Requirement: Read-only review completion

The reviewer launch SHALL prevent configured reviewer hooks from writing to the reviewed checkout. A change review SHALL require a successful final status check and an unchanged clean worktree before reporting completion.

#### Scenario: [cross-review/status-unavailable] Final inspection fails
- **WHEN** the reviewer succeeds but final git status fails with empty stdout
- **THEN** the runner exits nonzero, identifies the failed status check and ends with STATUS=ERROR

#### Scenario: [cross-review/hook-isolation] Hook attempts a write
- **WHEN** a configured reviewer hook would create a marker in the checkout
- **THEN** the checkout remains unchanged throughout review or the launch is refused before the hook can write

#### Scenario: [cross-review/dirty-review] Unexpected change
- **WHEN** a reviewer leaves an untracked file or moves HEAD
- **THEN** the runner exits nonzero with STATUS=ERROR

#### Scenario: [cross-review/clean-review] Successful clean review
- **WHEN** the reviewer succeeds, HEAD stays fixed and both status calls succeed with clean output
- **THEN** the runner exits 0 and ends with STATUS=COMPLETED
