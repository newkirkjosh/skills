## ADDED Requirements

### Requirement: Write-free path and state lookup

Path discovery, status reporting and state inspection SHALL leave the checkout and common Git directory unchanged, including caches, config, index, refs and objects. A clean filter the user configured, which Git runs to compare a file, MAY keep its own cache. They SHALL distinguish local branches from usable worktrees.

#### Scenario: [dev-routing/attached-path] Existing checkout
- **WHEN** a branch has an attached worktree with spaces in its path alongside a similarly named branch
- **THEN** lookup returns the exact path for the requested branch without writing

#### Scenario: [dev-routing/status-no-writes] Read-only status
- **WHEN** a user requests status for a behind or merged change
- **THEN** the response includes the current PR evidence and appropriate sync or close-out suggestion without performing either operation or writing files

#### Scenario: [dev-routing/state-no-cache] State helper inspection
- **WHEN** the state helper inspects the clean implemented fixture with an open PR
- **THEN** it retains the expected change and evaluation route without creating cache entries or changing repository files

#### Scenario: [dev-routing/branch-without-checkout] Local branch without usable checkout
- **WHEN** a merged layer still has a local branch but no attached worktree
- **THEN** branch evidence remains available for close-out and lookup returns no usable path without creating or pruning anything
