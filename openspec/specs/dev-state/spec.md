# dev-state Specification

## Purpose
How development state is inferred from change artifacts in checkouts and committed Git snapshots.

## Requirements

### Requirement: Committed artifacts require file objects

The state reader SHALL count only Git blobs as committed text artifacts. A tree MUST NOT supply artifact contents or establish ownership.

#### Scenario: [dev-state/proposal-tree] Directory at a proposal path
- **WHEN** a branch without a worktree has tasks and a proposal directory but no brief
- **THEN** the result matches an absent proposal and requests change-folder reconstruction

#### Scenario: [dev-state/proposal-blob] Valid proposal
- **WHEN** the same branch instead has a proposal blob
- **THEN** the change playbook requests scope-brief reconstruction

#### Scenario: [dev-state/inherited-tree] Inherited directory
- **WHEN** an inherited proposal directory changes only its children and no other ownership evidence exists
- **THEN** the reader assigns no ownership from the tree listing

#### Scenario: [dev-state/archived-tree] Archived directory
- **WHEN** the archived candidate has tasks and only a directory at the proposal path, without a brief
- **THEN** the directory does not establish an archived change folder
