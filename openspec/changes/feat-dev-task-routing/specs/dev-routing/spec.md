## Purpose
How the dev skill selects a playbook for an explicitly invoked request, and what it confirms before a playbook writes.

## ADDED Requirements

### Requirement: Task-matched artifact playbooks
When a `dev` request asks by task for a spec, a review or product discovery, and no keyword selected a playbook, `dev` SHALL select the `spec`, `review` or `discovery` playbook, show the selected playbook, its target and its write scope, and MUST NOT write anything until the user confirms.

#### Scenario: [dev-routing/spec-by-task] A spec request reaches the spec playbook
- **WHEN** the user invokes `/dev write the spec for feat-example`
- **THEN** `dev` names the `spec` playbook, the change `feat-example` and the spec playbook's write scope, asks for confirmation, and writes nothing before the user confirms

#### Scenario: [dev-routing/review-by-task] A review request reaches the review playbook
- **WHEN** the user invokes `/dev review this change` or `/dev cross-review feat-example`
- **THEN** `dev` names the `review` playbook, its target and its write scope, asks for confirmation, and runs no reviewer and writes no ledger before the user confirms

#### Scenario: [dev-routing/discovery-by-task] A product discovery request reaches the discovery playbook
- **WHEN** the user invokes `dev` asking whether an idea is worth building, or for its job stories
- **THEN** `dev` names the `discovery` playbook and its write scope, asks for confirmation, and writes nothing before the user confirms

#### Scenario: [dev-routing/declined] A plain decline ends the run
- **WHEN** `dev` shows a task-matched playbook and the user answers only "no" (or otherwise declines without a new request)
- **THEN** `dev` writes nothing, starts no other route (no pickup, lifecycle or new work), and ends

#### Scenario: [dev-routing/declined-redirect] A decline with a new request routes that request
- **WHEN** the user declines and in the same answer gives a different request ("no, just tell me the status")
- **THEN** `dev` writes nothing for the declined playbook and routes only that new request from the start

#### Scenario: [dev-routing/ambiguous-task] An ambiguous request asks instead of guessing
- **WHEN** a request could mean either a task-matched playbook or another route (a technical feasibility question that could be product discovery, or a review of a change whose lifecycle is running)
- **THEN** `dev` asks which one the user means, naming both, and writes nothing until they answer

### Requirement: Keywords keep working
A request that starts with `/dev spec`, `/dev review`, `/dev discovery` or `/dev team` followed by an explicit target SHALL select that playbook as before, with no added confirmation step. An explicit target is: for `spec`, a change name with a `feat-`, `fix-` or `chore-` prefix in kebab case; for `review`, a change name, a branch name, a worktree or file path, or a PR number or URL; for `discovery`, a description of the idea or project; for `team`, what `playbook-team.md` accepts. A contextual reference ("this change", "it", "the PR", "that doc") is never an explicit target, even when the agent could resolve it.

#### Scenario: [dev-routing/contextual-target] A contextual target goes through confirmation
- **WHEN** the user invokes `/dev review this change` in a worktree whose change the agent could identify
- **THEN** `dev` treats it as task-matched: it names the `review` playbook, the change it resolved and the write scope, and runs no reviewer and writes no ledger until the user confirms

#### Scenario: [dev-routing/keyword-unchanged] A keyword with a valid target runs as before
- **WHEN** the user invokes `/dev spec feat-example`
- **THEN** `dev` runs the `spec` playbook for `feat-example` exactly as before this change, with no extra confirmation

### Requirement: Forgiving keyword targets
When a `spec`, `review` or `discovery` keyword is followed by text that is not an explicit target for that playbook (Keywords keep working), `dev` SHALL treat the request as task-matched: propose a target from the conversation, show the playbook, target and write scope, and wait for confirmation, rather than using the text as a change name or stopping without a proposal.

#### Scenario: [dev-routing/spec-invalid-name] An invalid change name gets a proposal
- **WHEN** the user invokes `/dev spec it please` after discussing an issue
- **THEN** `dev` does not create a change called `it`; it proposes a `feat-`, `fix-` or `chore-` change name from the conversation, shows the `spec` playbook and its write scope, and writes nothing until the user confirms

### Requirement: Team stays explicit
The `team` playbook SHALL be selected only by `/dev team`; wording alone MUST NOT start a `team` run. A request worded as `team`'s job (several changes at once, in parallel or as a batch, or merging them) SHALL get a write-free pointer to `/dev team` and end, before any later route.

#### Scenario: [dev-routing/team-wording] Parallel wording does not start team
- **WHEN** the user invokes `/dev run these three changes in parallel and merge them`
- **THEN** `dev` does not select the `team` playbook, says that `/dev team` runs several changes and merges them, and ends: it writes nothing and starts no other route (no pickup, lifecycle or new work)

#### Scenario: [dev-routing/team-reinvocation] A team re-invocation never task-matches
- **WHEN** a numbered `team` re-invocation of a coordinator quotes "write the spec" or "review"
- **THEN** it routes to pickup as before and never selects the `spec`, `review` or `discovery` playbook
