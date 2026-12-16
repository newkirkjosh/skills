# Design: Task-matched routing for dev's named playbooks

## Step 1: The structural decision

**Boundary under decision:** how `dev`'s Routing (`skills/dev/SKILL.md`, routes 1–6) selects the four playbooks that write outside one lifecycle change: `team` (merges PRs), `discovery` (product artifacts outside the repository), `spec` (an uncommitted change folder) and `review` (an out-of-tree review ledger). Today route 2 selects them only by a keyword typed directly after `dev`, and the closing paragraph says wording never selects them.

**Requirements (issue #76, Acceptance):** task wording ("write the spec for X", "review this change") reaches the intended playbook or says plainly why not; no wording-selected route can merge, push or write outside its stated scope without an explicit confirmation; `SKILL.md`, `dev-state.sh` and its tests agree.

**Fixed constraints:** `dev` itself still loads only on explicit invocation; `team` merges, and the repository Merge policy in `AGENTS.md` names `/dev team` (changing `AGENTS.md` hands the merge to the owner); a numbered `team` re-invocation must keep routing to pickup.

**Affected modules:** `SKILL.md` Routing (route 2 and the closing paragraph); the "explicit use only / selected by name" lines in `references/spec-writer.md`, `playbook-review.md` and `playbook-discovery.md`; `references/dev-state.md` and `scripts/dev-state.py`, checked below.

## Step 2: Existing responsibilities

| Module | Responsibility today |
|---|---|
| Route 1 | Stops on an interrupted sync for the targeted change, before anything loads |
| Route 2 | Keyword selection of `team`, `discovery`, `spec`, `review`; `/dev learn` pointer |
| Route 3 | Write-free asks (status, investigation, prototype), matched by wording |
| Route 4 | Setup, matched by wording |
| Routes 5–6 | Existing state to pickup; new work to bug-fix or change, with the Scope Brief confirmation |
| `dev-state.py` | Inspects one change's lifecycle entry; never selects a named playbook (`dev-state.md`: "it does not read the team run state or select the `team` playbook"). A grep of `dev-state.py` and both test files finds no named-playbook routing |

**The demonstrated problem:** routes 3, 4 and 6 already match by task, so only route 2 behaves like subcommands. The keyword rule exists for safety ([`feat-dev-team-playbook/design.md`](../archive/feat-dev-team-playbook/design.md): each of these writes outside one change), not because task matching is wrong. Route 6 already shows the pattern that keeps task matching safe: show the choice and wait for confirmation before writing. The observed failure ("/dev spec it please" read as a change called "it") is a second, smaller problem: a keyword with an invalid target has no recovery.

**Boundaries to keep:** route 1 still runs first for any change a request targets; `team`'s merge authority stays behind its keyword; `dev-state.py` stays a one-change inspector.

## Step 3: Options

| | A. Task-match all four, confirm first | B. Task-match `spec`, `review`, `discovery`; `team` keyword-only | C. Keep keywords, make targets forgiving |
|---|---|---|---|
| Simplicity | One rule for all, but `team` needs its own pre-merge confirmation and an `AGENTS.md` Merge policy edit | One added route step with one confirmation rule; `team` unchanged | Smallest diff; Routing unchanged apart from the invalid-target fallback |
| Safety | A confirmed wording-selected run can merge; the confirmation is the only guard on merge authority | Nothing wording-selected can merge; the three playbooks' writes are all shown before they happen | Unchanged |
| Fixes "review this change" | Yes | Yes | No: wording still routes elsewhere |
| Fixes "/dev spec it please" | Only with C's fallback added | Only with C's fallback added | Yes |
| Testability | Same as B, plus merge-path checks | Prose routing, checked by the evaluator reading and by trial requests | Same |
| Maintainability | Merge policy, `team-merge-gate.md` and `team` preflight all reference the keyword | Three playbook headers and route 2 change | Users keep learning keywords; the issue's complaint stands |

**YAGNI check:** a separate confirmation for the keyword form (A and B could add one) earns nothing: typing the keyword is already the explicit choice. Not added.

## Step 4: Recommendation

**B, plus C's invalid-target fallback.** Route 2 keeps its keywords exactly as they are. A new step after the keywords matches a request by task to `spec`, `review` or `discovery`, shows the playbook, target and write scope, and writes nothing until the user confirms (the route 6 pattern). A `spec`, `review` or `discovery` keyword followed by something that is not an explicit target for that playbook is handled by the same task-match step, which proposes a target instead of using the words as a change name. `team` stays keyword-only.

**Explicit targets** (the only forms that keep the keyword's no-confirmation path): `spec`, a kebab-case change name with a `feat-`, `fix-` or `chore-` prefix; `review`, a change name, branch name, worktree or file path, or PR number or URL; `discovery`, a description of the idea or project; `team`, what `playbook-team.md` already accepts. A contextual reference ("this change", "it", "the PR") is never explicit, even when the agent could resolve it, so `/dev review this change` always confirms first.

**Decline:** a plain "no" to the confirmation ends the run: nothing is written and no other route runs (falling through would reach pickup or new work, which declining never authorizes). Only a replacement request in the answer ("no, just the status") is routed, from the start, as that request.

**Placement:** the task-match step sits in route 2, after the keyword bullets and before route 3, so precedence is: interrupted sync, keyword, task-matched artifact playbook (confirmed) or the `team` pointer, write-free asks, setup, existing state, new work. Route 1 already applies to the change a `spec` or `review` request targets; a task-matched request gets the same check once its target is known, before the confirmation.

**Team wording:** a request worded as `team`'s job (several changes at once, in parallel or as a batch, or merging them) gets a write-free pointer, as `/dev learn` does today: it says `/dev team` runs several changes and merges them, and ends, before route 3. Without this stop it would fall through to pickup or new work and start a lifecycle the user did not ask for.

**Ambiguity:** a request that fits both a task-matched playbook and another route (a feasibility question that could be product discovery; "review" of a change whose lifecycle is running, which could mean Phase 4) asks which one the user means, naming both. A numbered `team` re-invocation never task-matches.

**What it sacrifices:** one confirmation round trip on every task-worded spec, review or discovery request, and `team` still needs its keyword. A is preferable only if the owner wants wording to start merging runs, which the issue's own constraints argue against.

**`dev-state.sh`:** no change. It never routes named playbooks, so it already agrees with any of these options; `dev-state.md`'s statement that it does not select `team` stays true.

## Motivation

Issue #76: `dev` is meant to be one entry point that routes by task. Users who describe the work are sent to the wrong route, and a keyword with a bad target fails without a proposal.

## Drawbacks

- Task matching is judgment, not a string test: two agents may read borderline wording differently. The confirmation step and the ambiguity rule bound the cost of a misread to one question.
- Prose routing has no script test; the evaluator checks each scenario by reading the Routing text and by trial requests.

## Open questions

- None blocking. The owner chooses among A, B and C at design approval.
