# dev-routing Specification

## Purpose
How the dev skill selects a playbook for an explicitly invoked request, and what it confirms before a playbook writes.

## Requirements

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
A request worded as `team`'s job (several changes at once, in parallel or as a batch, or merging them), or one starting with `/dev team`, SHALL select the `team` playbook. Before the run lock, holds, preflight or any other write, `team` SHALL resolve its set of changes read-only and show the queue: each change, its order, and its disposition (`merge`, or `merge-ready` with the reason). It MUST NOT start until the user gives an explicit, unqualified go-ahead on the exact queue shown; a request to show or state the plan is not a go-ahead, and a go-ahead with conditions or changes requires a revised queue and a fresh go-ahead. After the lock, the re-resolved set MUST NOT grow and a disposition MUST NOT widen. The approved queue (each change with its disposition) and the go-ahead message SHALL be logged in the run state when the run lock is taken, for reporting only.

#### Scenario: [dev-routing/team-by-task] Team wording shows the queue
- **WHEN** the user invokes `/dev run these three changes in parallel and merge them`
- **THEN** `dev` selects `team`, shows the three changes in order with which would be merged and which would stop at merge-ready and why, and takes no run lock, starts no worker and writes nothing until the user says go

#### Scenario: [dev-routing/team-keyword-queue] The keyword also waits for the go-ahead
- **WHEN** the user invokes `/dev team feat-a feat-b`
- **THEN** `team` shows the queue for `feat-a` and `feat-b` and waits for the go-ahead before taking the run lock

#### Scenario: [dev-routing/plan-not-go] Asking for the plan is not a go-ahead
- **WHEN** the queue is shown and the user replies "what would you merge first?" or "show me the plan"
- **THEN** `team` answers and still waits; it starts only on an explicit go-ahead

#### Scenario: [dev-routing/queue-logged] The approved queue is logged
- **WHEN** the user gives the go-ahead for a queue
- **THEN** the run state logs each change with its disposition and the go-ahead message verbatim, written when the run lock is taken and before any worker starts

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
An agent SHALL merge a PR only with the user's go-ahead for that PR: in an active `team` run, the run's queue as the user approved it lists the PR's change with effective disposition `merge`, as the run's lock-owning supervisor verifies from its own copy; or the user asks it to merge that PR. The repository Merge policy in `AGENTS.md` SHALL state this grant. The `team` merge gate MUST decide membership and disposition from the supervisor's own copy only, never from the run-state log, and MUST refuse when the supervisor no longer holds its copy.

#### Scenario: [dev-routing/merge-outside-queue] A PR outside the approved queue is not merged
- **WHEN** during a `team` run a PR becomes merge-ready whose change is not in the queue the supervisor showed and the user approved
- **THEN** the merge gate refuses it and the PR stops at merge-ready, with the reason in the report

#### Scenario: [dev-routing/supervisor-lost] A supervisor without its copy refuses every merge
- **WHEN** the supervisor no longer holds the queue it showed (lost context, a different session, a resumed run)
- **THEN** the merge gate refuses, and each remaining PR stops at merge-ready

#### Scenario: [dev-routing/log-edited] An edited log grants nothing
- **WHEN** after the go-ahead the run-state log is changed so that a change approved as `merge-ready` reads `merge`, or a new change is added to it
- **THEN** the merge gate still decides from the supervisor's copy and refuses that change

#### Scenario: [dev-routing/narrowed-stays] A narrowed disposition holds at merge time
- **WHEN** a change approved as `merge` is narrowed to `merge-ready` after the lock because its plan touches a reserved path, and its final PR no longer touches that path
- **THEN** the merge gate still refuses it and the PR stops at merge-ready

#### Scenario: [dev-routing/no-escalation] A change approved as merge-ready is never merged in the run
- **WHEN** a change was approved with disposition `merge-ready` and the Merge policy on the default branch later allows `team` to merge it
- **THEN** the merge gate refuses it and the PR stops at merge-ready; merging it needs a new run and a new go-ahead

#### Scenario: [dev-routing/policy-states-grant] The Merge policy states the grant
- **WHEN** a reader opens the Merge policy in `AGENTS.md`
- **THEN** it says an agent merges a PR only with the user's go-ahead for it, either an active `team` run whose approved queue lists that change for merging, as the run's supervisor verifies, or a request to merge that PR, and keeps the gates and reserved paths unchanged

### Requirement: Development workflow entry points

The catalog SHALL expose development orchestration through dev and keep its internal playbooks and authoring references out of the standalone skill list. Learning and single-task helpers SHALL retain their independent entry points.

#### Scenario: [dev-routing/workflow-inventory] Catalog exposes the intended entry points
- **WHEN** a fresh catalog is installed into isolated host directories
- **THEN** dev resolves team, discovery, review, spec writing and architecture internally, with no standalone team, discovery, cross-review, spec-writer or arch-review skill

#### Scenario: [dev-routing/standalone-helpers] Single-task invocation stays bounded
- **WHEN** a user explicitly invokes github, linear or verify-change for a single task
- **THEN** the requested skill is available without starting a dev lifecycle or team run

#### Scenario: [dev-routing/learn-handoff] A qualifying correction reaches learning once
- **WHEN** a team coordinator reports one previously uncaptured qualifying correction at final handoff and the supervisor can deliver the full report to the user before the final message
- **THEN** the coordinator passes the statement without writing the inbox and the reporting supervisor calls standalone learn in note mode once after reporting the result

#### Scenario: [dev-routing/final-only-handoff] Only the final message reaches the user
- **WHEN** a qualifying correction reaches a supervisor that can deliver the report only in its final message
- **THEN** the supervisor includes the full result and lesson statement, marks it unrecorded and points to `/learn note` without invoking learn or writing the inbox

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
