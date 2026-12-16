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
- **WHEN** `dev` shows a task-matched playbook or a `team` queue and the user answers only "no" (or otherwise declines without a new request)
- **THEN** `dev` writes nothing, starts no other route (no pickup, lifecycle or new work), and ends

#### Scenario: [dev-routing/declined-redirect] A decline with a new request routes that request
- **WHEN** the user declines and in the same answer gives a different request ("no, just tell me the status")
- **THEN** `dev` writes nothing for the declined playbook and routes only that new request from the start

#### Scenario: [dev-routing/ambiguous-task] An ambiguous request asks instead of guessing
- **WHEN** a request could mean either a task-matched playbook or another route (a technical feasibility question that could be product discovery, or a review of a change whose lifecycle is running)
- **THEN** `dev` asks which one the user means, naming both, and writes nothing until they answer

### Requirement: Keywords keep working
A request that starts with `/dev spec`, `/dev review` or `/dev discovery` followed by an explicit target SHALL select that playbook as before, with no added confirmation step. An explicit target is: for `spec`, a change name with a `feat-`, `fix-` or `chore-` prefix in kebab case; for `review`, a change name, a branch name, a worktree or file path, or a PR number or URL; for `discovery`, a description of the idea or project. `/dev team` selects `team` as before, but always shows its queue for a go-ahead (Team by task). A contextual reference ("this change", "it", "the PR", "that doc") is never an explicit target, even when the agent could resolve it.

#### Scenario: [dev-routing/contextual-target] A contextual target goes through confirmation
- **WHEN** the user invokes `/dev review this change` in a worktree whose change the agent could identify
- **THEN** `dev` treats it as task-matched: it names the `review` playbook, the change it resolved and the write scope, and runs no reviewer and writes no ledger until the user confirms

#### Scenario: [dev-routing/keyword-unchanged] A keyword with an explicit target runs as before
- **WHEN** the user invokes `/dev spec feat-example`
- **THEN** `dev` runs the `spec` playbook for `feat-example` exactly as before this change, with no extra confirmation

### Requirement: Forgiving keyword targets
When a `spec`, `review` or `discovery` keyword is followed by text that is not an explicit target for that playbook (Keywords keep working), `dev` SHALL treat the request as task-matched: propose a target from the conversation, show the playbook, target and write scope, and wait for confirmation, rather than using the text as a change name or stopping without a proposal.

#### Scenario: [dev-routing/spec-invalid-name] An invalid change name gets a proposal
- **WHEN** the user invokes `/dev spec it please` after discussing an issue
- **THEN** `dev` does not create a change called `it`; it proposes a `feat-`, `fix-` or `chore-` change name from the conversation, shows the `spec` playbook and its write scope, and writes nothing until the user confirms

### Requirement: Team by task, with a queue go-ahead
A request worded as `team`'s job (several changes at once, in parallel or as a batch, or merging them), or one starting with `/dev team`, SHALL select the `team` playbook. Before the run lock, holds, preflight or any other write, `team` SHALL resolve its set of changes read-only and show the queue: each change, its order, and its disposition (`merge`, or `merge-ready` with the reason). It MUST NOT start until the user gives an explicit, unqualified go-ahead on the exact queue shown; a request to show or state the plan is not a go-ahead, and a go-ahead with conditions or changes requires a revised queue and a fresh go-ahead. After the lock, the re-resolved set MUST NOT grow and a disposition MUST NOT widen. The approved queue (each change with its disposition), the go-ahead message and a digest of the shown queue SHALL be recorded in the run state when the run lock is taken.

#### Scenario: [dev-routing/team-by-task] Team wording shows the queue
- **WHEN** the user invokes `/dev run these three changes in parallel and merge them`
- **THEN** `dev` selects `team`, shows the three changes in order with which would be merged and which would stop at merge-ready and why, and takes no run lock, starts no worker and writes nothing until the user says go

#### Scenario: [dev-routing/team-keyword-queue] The keyword also waits for the go-ahead
- **WHEN** the user invokes `/dev team feat-a feat-b`
- **THEN** `team` shows the queue for `feat-a` and `feat-b` and waits for the go-ahead before taking the run lock

#### Scenario: [dev-routing/plan-not-go] Asking for the plan is not a go-ahead
- **WHEN** the queue is shown and the user replies "what would you merge first?" or "show me the plan"
- **THEN** `team` answers and still waits; it starts only on an explicit go-ahead

#### Scenario: [dev-routing/queue-recorded] The approved queue is recorded
- **WHEN** the user gives the go-ahead for a queue
- **THEN** the run state records each change with its disposition, the go-ahead message verbatim and the shown queue's digest, written when the run lock is taken and before any worker starts

#### Scenario: [dev-routing/preview-no-writes] The preview writes nothing
- **WHEN** `team` shows the queue and the user has not yet answered
- **THEN** no run lock, hold, preflight probe, worktree, brief or other file exists from this run

#### Scenario: [dev-routing/queue-frozen] The approved set never grows
- **WHEN** the user approved "every approved change" and, after the lock, a change folder that was not in the shown queue is now approved
- **THEN** `team` does not start that change and reports it as excluded from this run

#### Scenario: [dev-routing/conditional-go] A conditional go-ahead gets a revised queue
- **WHEN** the queue lists `feat-b` with disposition `merge` and the user replies "go, but don't merge feat-b"
- **THEN** `team` shows a revised queue with `feat-b` as `merge-ready` and waits for a fresh go-ahead, taking no run lock until then

#### Scenario: [dev-routing/team-reinvocation] A team worker invocation never task-matches
- **WHEN** a numbered `team` worker invocation, invocation 1 included, carries the run's brief with batch or merge wording, or quotes "write the spec" or "review"
- **THEN** it routes to pickup as before and never selects `team`, `spec`, `review` or `discovery`

### Requirement: Merge grant
An agent SHALL merge a PR only with the user's go-ahead for that PR: in an active `team` run, the run's queue as the user approved it lists the PR's change with effective disposition `merge`, as the run's lock-owning supervisor verifies from its own copy; or the user asks it to merge that PR. The repository Merge policy in `AGENTS.md` SHALL state this grant. The `team` merge gate MUST decide membership and disposition from the supervisor's copy, and MUST refuse when the SHA-256 recomputed over the recorded queue entries differs from the supervisor's digest, the record is missing or unreadable, or the supervisor no longer holds its copy.

#### Scenario: [dev-routing/merge-outside-queue] A PR outside the approved queue is not merged
- **WHEN** during a `team` run a PR becomes merge-ready whose change is not in the recorded approved queue
- **THEN** the merge gate refuses it and the PR stops at merge-ready, with the reason in the report

#### Scenario: [dev-routing/merge-record-missing] A missing or altered queue record refuses every merge
- **WHEN** the `team` merge gate cannot read the recorded approved queue, its digest differs from the one the supervisor holds, or the supervisor no longer holds the queue it showed
- **THEN** it refuses the merge, and the PR stops at merge-ready

#### Scenario: [dev-routing/record-edited] An edited record entry is caught
- **WHEN** after the go-ahead a recorded entry is changed from `merge-ready` to `merge` and the recorded digest field is left as it was
- **THEN** the digest the supervisor recomputes over the entries differs from the one it holds, and the merge gate refuses

#### Scenario: [dev-routing/narrowed-stays] A narrowed disposition holds at merge time
- **WHEN** a change approved as `merge` is narrowed to `merge-ready` after the lock because its plan touches a reserved path, and its final PR no longer touches that path
- **THEN** the merge gate still refuses it and the PR stops at merge-ready

#### Scenario: [dev-routing/no-escalation] A change approved as merge-ready is never merged in the run
- **WHEN** a change was approved with disposition `merge-ready` and the Merge policy on the default branch later allows `team` to merge it
- **THEN** the merge gate refuses it and the PR stops at merge-ready; merging it needs a new run and a new go-ahead

#### Scenario: [dev-routing/policy-states-grant] The Merge policy states the grant
- **WHEN** a reader opens the Merge policy in `AGENTS.md`
- **THEN** it says an agent merges a PR only with the user's go-ahead for it, either an active `team` run whose approved queue lists that change for merging, as the run's supervisor verifies, or a request to merge that PR, and keeps the gates and reserved paths unchanged
