# Design: Task-matched routing for dev's playbooks

## Step 1: The structural decision

**Boundary under decision:** how `dev`'s Routing (`skills/dev/SKILL.md`, routes 1–6) selects the four playbooks that write outside one lifecycle change: `team` (merges PRs), `discovery` (product artifacts outside the repository), `spec` (an uncommitted change folder) and `review` (an out-of-tree review ledger), and what authorizes `team` to merge once wording can select it. Today route 2 selects them only by a keyword typed directly after `dev`, and the closing paragraph says wording never selects them.

**Requirements (issue #76, Acceptance):** task wording ("write the spec for X", "review this change") reaches the intended playbook or says plainly why not; no wording-selected route can merge, push or write outside its stated scope without an explicit confirmation; `SKILL.md`, `dev-state.sh` and its tests agree. **Owner requirement at design review:** "I don't really ever want to specify `/dev team` explicitly", with the merge policy in `AGENTS.md` evaluated for that.

**Fixed constraints:** `dev` itself still loads only on explicit invocation; a numbered `team` re-invocation keeps routing to pickup; the Merge policy and Code Review Rules sections of `AGENTS.md` are reserved paths, so a PR that edits them is merged by the owner.

**Affected modules:** `SKILL.md` Routing (route 2 and its closing paragraph) and Invocation boundary; the "explicit use only / selected by name" lines in `references/spec-writer.md`, `playbook-review.md`, `playbook-discovery.md` and `playbook-team.md`; `playbook-team.md` step 3 ("Do not ask to confirm a clearly scoped request"); `team-run-state.md` (where the approved queue is recorded); `team-merge-gate.md` gate 2; `AGENTS.md` Merge policy; `references/dev-state.md` and `scripts/dev-state.py`, checked below.

## Step 2: Existing responsibilities

| Module | Responsibility today |
|---|---|
| Route 1 | Stops on an interrupted sync for the targeted change, before anything loads |
| Route 2 | Keyword selection of `team`, `discovery`, `spec`, `review`; `/dev learn` pointer |
| Route 3 | Write-free asks (status, investigation, prototype), matched by wording |
| Route 4 | Setup, matched by wording |
| Routes 5–6 | Existing state to pickup; new work to bug-fix or change, with the Scope Brief confirmation |
| `playbook-team.md` step 3 | Starts without confirmation when the scope is clear: the typed keyword is the grant |
| `team-merge-gate.md` gate 2 | Policy must let an agent merge under `team`, naming it "as `/dev team` or as `dev`'s `team` playbook in any wording"; the PR touches no reserved path |
| `AGENTS.md` Merge policy | "An agent merges a PR only under `dev`'s `team` playbook (`/dev team`), or when the user asks it to merge that PR" |
| `dev-state.py` | Inspects one change's lifecycle entry; never selects a named playbook (`dev-state.md`: "it does not read the team run state or select the `team` playbook"). A grep of `dev-state.py` and both test files finds no named-playbook routing |

**The demonstrated problem:** routes 3, 4 and 6 already match by task, so only route 2 behaves like subcommands. The keyword rule exists for safety ([`feat-dev-team-playbook/design.md`](../archive/feat-dev-team-playbook/design.md): each of these writes outside one change), not because task matching is wrong. Route 6 already shows the pattern that keeps task matching safe: show the choice and wait for confirmation before writing. For `team`, the keyword is also the merge grant (step 3 starts without asking). pstack routes its merging playbooks by task and puts the safety in the operator's grant instead ([`autopilot-full.md` step 1](https://github.com/cursor/plugins/blob/dd24b6707267cd89c6621c4efc6fa91a1d0666ec/pstack/skills/poteto-mode/playbooks/autopilot-full.md): "The grant covers only the queue's items [...] A request to state the plan is not a go"). The observed failure ("/dev spec it please" read as a change called "it") is a second, smaller problem: a keyword with an invalid target has no recovery.

**Boundaries to keep:** route 1 runs first for any change a request targets; `team` merges only through its merge gate; `dev-state.py` stays a one-change inspector.

## Step 3: Options

### Routing

| | A. Task-match all four; `team` merges only an approved queue | B. Task-match `spec`, `review`, `discovery`; `team` keyword-only | C. Keep keywords, make targets forgiving |
|---|---|---|---|
| Simplicity | One routing rule; `team` gains a queue go-ahead and the policy names the grant | One added route step; `team` unchanged | Smallest diff |
| Safety | Nothing merges without a go-ahead on a shown queue, keyword or not; merges limited to that queue | Nothing wording-selected can merge; keyword is the grant | Unchanged |
| Owner's "never type `/dev team`" | Met | Not met | Not met |
| Fixes "review this change" | Yes | Yes | No |
| Fixes "/dev spec it please" | With C's fallback | With C's fallback | Yes |
| Testability | Prose routing checked by the evaluator; the queue check in gate 2 is a concrete record comparison | Prose routing only | Same |
| Maintainability | Policy, gate 2, team step 3 and run state change together | Three playbook headers and route 2 | Users keep learning keywords |

### Merge policy (for A)

| | P0. Leave `AGENTS.md` as is | P1. Swap the parenthetical | P2. One grant concept |
|---|---|---|---|
| Text | unchanged | "under `dev`'s `team` playbook, for a queue the user approved" | "An agent merges a PR only with the user's go-ahead for that PR: a `team` queue the user approved that lists it, or the user asking it to merge that PR" |
| Gate 2 still passes | Yes: it already accepts "`dev`'s `team` playbook in any wording" | Yes | Yes, after gate 2's naming rule is reworded to the grant |
| Says what authorizes a merge | No: "(`/dev team`)" reads as the trigger, and a wording-selected run contradicts it | Yes, for `team` | Yes, for both paths, in one sentence |
| Checkable at merge time | No new check | Gate 2 checks the PR is in the recorded approved queue | Same check; the direct-request path is unchanged |
| Owner merges this PR | No (no reserved edit) | Yes | Yes |
| Reviewer friction | Codex and CodeRabbit read `AGENTS.md`; routing that lets wording start merges while the policy names the keyword is a contradiction a reviewer flags | None | None |

**Rejected outright:** removing the agent-merge path (the owner wants `team` to merge), and pstack's "never block on the human" for merges (no go-ahead at all), which would let a misread request merge.

**YAGNI check:** a separate confirmation for a keyword form of `spec`, `review` or `discovery` earns nothing: typing the keyword is the explicit choice. Not added. `team` is different: its go-ahead is the merge grant, so it applies to the keyword too.

## Step 4: Recommendation

**Routing A, plus C's invalid-target fallback; merge policy P2.**

**Task-matched artifact playbooks.** Route 2 keeps its keywords. A new step after them matches a request by task to `spec`, `review` or `discovery`, shows the playbook, target and write scope, and writes nothing until the user confirms (the route 6 pattern). A `spec`, `review` or `discovery` keyword followed by something that is not an explicit target is handled by the same step, which proposes a target instead of using the words as a change name.

**Explicit targets** (the only forms that keep a keyword's no-confirmation path): `spec`, a kebab-case change name with a `feat-`, `fix-` or `chore-` prefix; `review`, a change name, branch name, worktree or file path, or PR number or URL; `discovery`, a description of the idea or project. A contextual reference ("this change", "it", "the PR") is never explicit, even when the agent could resolve it, so `/dev review this change` always confirms first.

**`team` by task, with a queue go-ahead.** A request worded as `team`'s job (several changes at once, in parallel or as a batch, or merging them), or `/dev team`, selects `team`. Before the run lock or any other write, `team` resolves the set read-only and shows the queue: each change, its order, whether it would be merged or stop at merge-ready (and why: a reserved path, no policy), and that every merge still passes the merge gate. It starts only on an explicit go; a request to show or state the plan is not a go. `team-run-state.md` records the approved queue (feat-names and the go-ahead message, verbatim) when the run lock is taken. `playbook-team.md` step 3 changes from "do not ask to confirm" to "show the queue and wait for the go-ahead; ask nothing else when the scope is clear".

**Merge grant (P2).** `AGENTS.md`: "An agent merges a PR only with the user's go-ahead for that PR: a `team` queue the user approved that lists it (under `dev`'s `team` playbook), or the user asking it to merge that PR." The rest of the section (gates, reserved paths, CodeRabbit throttling) is unchanged. `team-merge-gate.md` gate 2: the policy must grant merges under `dev`'s `team` playbook (wording as today, plus the grant form), and the PR's change must be in the run's recorded approved queue; a missing or unreadable record, or a PR outside it, is a refusal.

**Decline.** A plain "no" to any confirmation (an artifact playbook or a `team` queue) ends the run: nothing is written and no other route runs (falling through would reach pickup or new work, which declining never authorizes). Only a replacement request in the answer ("no, just the status") is routed, from the start, as that request.

**Placement.** The task-match step sits in route 2, after the keyword bullets and before route 3, so precedence is: interrupted sync, keyword, task-matched playbook (confirmed), write-free asks, setup, existing state, new work. Route 1 already applies to the changes a `spec`, `review` or `team` request targets; a task-matched request gets the same check once its targets are known, before the confirmation.

**Ambiguity.** A request that fits a task-matched playbook and another route (a feasibility question that could be product discovery; "review" of a change whose lifecycle is running, which could mean Phase 4; "finish feat-x" that could mean one lifecycle run or a one-change `team` run) asks which one the user means, naming both. A numbered `team` re-invocation never task-matches.

**What it sacrifices:** one confirmation round trip on every task-worded request and on every `team` run, keyword included (today the keyword starts it at once); and the owner merges this PR, because it edits the reserved Merge policy. P0 is preferable only if the owner wants to avoid that merge and accepts a policy that no longer describes how merges are authorized.

**`dev-state.sh`:** no change. It never routes named playbooks, so it agrees with this routing; `dev-state.md`'s statement that it does not select `team` stays true.

## Motivation

Issue #76: `dev` is meant to be one entry point that routes by task. Users who describe the work are sent to the wrong route, and a keyword with a bad target fails without a proposal. The owner does not want to type `/dev team` to run several changes.

## Drawbacks

- Task matching is judgment, not a string test: two agents may read borderline wording differently. The confirmation steps and the ambiguity rule bound the cost of a misread to one question.
- Prose routing has no script test; the evaluator checks each scenario by reading the Routing text and by trial requests.
- A `team` run now always waits once for the go-ahead, which a fully unattended start can't give; `team` already requires one interactive session (`playbook-team.md`, v1), so nothing that works today is lost.

## Open questions

- None blocking. The owner approved routing B at the first review, then asked for `team` by task and an evaluation of the Merge policy; this revision recommends A with P2 for their approval.
