# Team

**Write scope:** nothing at all until the user's go-ahead (step 0 is read-only); then writes run state under `<common git dir>/team/` (`references/team-run-state.md`), plus preflight's disposable probe: a scratch worktree, branch and files (one in that worktree, one in the evaluator's scratch directory), removed before any change starts (or left, with the run lock, for the user to check when their removal can't be shown), and, where commits are signed, one unreferenced signed commit object its signing check leaves in the object database (`references/team-preflight.md`); `git fetch origin` updates remote-tracking refs at each merge-gate pass; launches and supervises one `dev` coordinator per change, each making its own lifecycle writes (commits, pushes, its PR, tracker writes, and after a merge the archive check, worktree removal and layer-branch deletion of Phase 6) under `dev`'s authority for that change; merges a PR only after re-checking every gate (`references/team-merge-gate.md`); and never writes code itself. The terminal report is the final report: one row per change, merged, merge-ready or blocked, followed by the lesson records `learn` writes in note mode (Lessons at handoff in `references/lifecycle.md`).

## When to Use

**Selected by the keyword or by task, started only on a go-ahead.** `/dev team`, or a request worded as this playbook's job (several changes at once, in parallel or as a batch, or merging them), with a set of changes: feat-names, "every approved change in `openspec/changes/`", or a parent issue whose sub-issues map to change folders.

**The workflow ends at its handoff**: the final report, when every change in scope is merged, merge-ready, or stopped with a reason. A later request (a status question, one PR's fix) is handled directly unless the user starts `team` again, and a new run needs its own go-ahead. A numbered worker invocation (`invocation <i>`, invocation 1 included) is never a request to start `team`: it routes to pickup, whatever batch or merge wording the run's brief carries.

## What it is

`team` is a launcher and supervisor for `dev`, not a second lifecycle. Each change runs under its **own `dev` coordinator**, a background subagent of this session with its own context and worktree: `dev` already says a single session juggling several changes runs out of context. Subagents nest, so each coordinator spawns its own test author, implementer and evaluator. `team` writes no code and opens no PRs. It is the one workflow that merges: `dev` stops at merge-ready, and `team` merges after re-checking every gate itself (`references/team-merge-gate.md`), as in fx's `team`. What it adds is what an unattended batch needs: dependency order, a concurrency cap, a standing instruction to run without pausing, and someone checking every worker so a stall is noticed by `team`, not the user.

It depends only on the host agent's own tools (spawn, wait, continue, stop) plus `git`, `gh` and `wt`, so it runs the same under any interface the user is trying.

**v1 never recovers anything automatically.** One run per repository, in one interactive session. Any state `team` can't prove clean (an interrupted run, a worker it can't show stopped, an unverified merge, an interrupted sync, an unanswered permission prompt) stops that change with a **hold** that every later run honors until the user clears it (`references/team-run-state.md`).

## Session operations

Concrete syntax, as in `dev`, is an example; the host adapters reference in `dev` has both hosts' operations.

| Operation | Claude Code | Codex |
|---|---|---|
| **Start** | `Agent`, general-purpose, `run_in_background: true`, tier `large`, and **no `name`**: a named spawn can become an agent-team teammate, with a different lifecycle. Record the returned agent ID. | `spawn_agent` with `fork_turns: "none"`, `task_name` `dev_` plus the feat-name with hyphens as underscores; record the agent ID it returns (the task name is only a label) |
| **Wait** | The completion notification, plus one heartbeat: a background `Bash` command, `sleep 540` with `timeout: 600000`, which stays inside the tool's limit | `wait_agent` with `timeout_ms` 600000, before the turn ends |
| **Continue** | `SendMessage` to the agent ID; it resumes in the background and its next final message arrives as a completion | `followup_task` |
| **Check** | the worker’s role-ID/evidence inventory and per-ID task completion/stop results (dev’s host adapter), output file, new commits (`git log -1 --format='%h %cI' refs/heads/<branch>`), PR state | new commits, PR state, the child's status |
| **Stop** | `TaskStop` | The verified stop operation from dev’s host adapter: current `interrupt_agent` plus `list_agents`, or a supplied legacy `close_agent` |

Only a `TEAM:` line in the final report of the invocation being waited on counts as a handoff, and only with the latest invocation number. A Claude Code worker may yield an interim turn while waiting for a nested role’s completion notification (dev’s host adapters); that does not finish the invocation.

## Steps

### 0. Preview and go-ahead

Read-only, and before the run lock, holds, preflight or any other write: no lock, hold, probe, worktree, brief or file exists from this run until the user answers. Resolve the set of changes with the read-only rules of `dev`'s Routing step 1 (`git worktree list --porcelain` and `git branch --list`, never `wt list`; the change folders as step 2 below describes), put them in dependency order (step 3), and give each a **disposition**:

- `merge`: the Merge policy at the repository's current default tip lets `team` merge it, and its planned paths touch nothing the policy reserves. Read both from the host without writing anything locally (no fetch, which writes refs): the tip with `gh api repos/<owner>/<repo>/git/ref/heads/<default> --jq .object.sha`, then the policy at that SHA with `gh api repos/<owner>/<repo>/contents/AGENTS.md?ref=<sha> --jq .content | base64 -d`. If either read fails, show no queue: report that the policy can't be verified and stop. Gate 2 re-checks the policy at its own pinned SHA on every pass, and a disposition can only narrow.
- `merge-ready (<reason>)`: a reserved path or no policy; `team` runs it to merge-ready and never merges it.

A change step 2 would not accept (missing artifacts, an architectural change without design approval) gets no disposition: list it as **excluded**, with the reason, and never start it. Show the queue (each change, its order, its disposition and the reason, then the excluded changes) and wait. Only an explicit, unqualified go on the exact queue shown starts the run. A request to show the plan is not a go, and neither is a request to state it ("show me the plan", "what would you merge first?"): answer it and keep waiting. A go with conditions or changes ("go, but don't merge feat-b", "skip feat-c") is not a go on that queue: apply the conditions, show the revised queue (after "don't merge feat-b", `feat-b` shows as `merge-ready`) and wait for a fresh go, taking no lock until then. A plain decline ends the run (`dev`'s Routing). The supervisor keeps the queue it showed, with each change's effective disposition, in its own context: that copy is the only merge grant (`references/team-merge-gate.md`, gate 2).

### 1. Lock and preflight

1. Take the run lock, write the approved queue and the go-ahead message verbatim to the log beside it (`references/team-run-state.md`; reporting only, never read to decide a merge), and scan for holds and unretired merge intents. Lock held by another run: say so and stop. Also inspect every change record repository-wide, in scope or not: one that isn't final gets a hold, recording `stop unconfirmed` unless the host shows its worker and roles stopped. A hold recording `stop unconfirmed`, or any hold whose worker and roles are not shown stopped, means agent capacity cannot be proven: report it, release the lock and stop before spawning any probe, until the user clears it. A merge-only hold from an unretired intent blocks every merge but allows launches and supervision when worker capacity is proven; the affected change itself remains held. A new hold whose worker and roles are confirmed stopped does not block unrelated launches.
2. Run `references/team-preflight.md`. Any failure: say which and remove the run lock if no probe was ever started. Otherwise stop the probes, and remove the lock only once the host shows them stopped and the probe coordinator's report confirms its scratch worktree, branch and files are gone. If either can't be shown (a spawn that may have happened, a role that never reported what it wrote), leave the lock and tell the user what to check.

### 2. Scope

1. Resolve the set of changes. Accept only change folders from dev's change or bug-fix front ends; setup and write-free playbooks are not team jobs. Each needs a change folder (`openspec/changes/<feat-name>/` with `scope-brief.md`, `proposal.md` and `tasks.md`, which step 3 orders by; look where `dev`'s `references/lifecycle.md` Entry detection looks, since it may be on a layer branch or already archived there), and an `architectural` one also needs the user's approval of its design (`dev`'s `references/playbook-change.md`, Phase 0). A change without either isn't ready: list it as "needs `dev` change or bug-fix front end first" and leave it out. A held change is listed as `blocked: held (<reason>)` and left out. A change with a record from an earlier run that never reached a final state is inspected, reported and held. A final `blocked` record with no hold is replaced when the change launches again.
2. Write the run's brief: the user's request **verbatim**, the changes in scope, and anything they said is out of scope. It goes into every worker's prompt beside that change's own `scope-brief.md`.
3. **Freeze.** Re-resolve the set now that the lock is held. The approved set never grows: a change that appears only now (a newly approved folder under "every approved change") is excluded and reported as not in this run, never started. A change that has become ineligible is dropped and reported. A disposition can narrow (`merge` to `merge-ready`, when the fresh check finds a reserved path) and the narrowing is logged, but it never widens. Scope that is genuinely ambiguous or contradictory is settled in step 0, before the lock.

### 3. Order

Held, blocked and not-ready changes stay in the graph as unsatisfied prerequisites; they are only ineligible to launch, so anything depending on them stays unstarted.

Build the dependency order from each change's `proposal.md` and `tasks.md` (an explicit "depends on", or a layer that needs another change's code) and from blocking relations on the tracker issues. Two changes that edit the same files run one after the other even without a stated dependency: parallel branches touching one file end in conflicts after the first squash merge. A dependent starts only when its dependency is `done` (every layer merged and closed out), never after one layer's merge.

**Concurrency:** at most three `dev` workers on Claude Code. On Codex one at a time: slots are shared across the whole agent tree, and each worker needs room for its roles.

### 4. Launch

For each unblocked change, within the concurrency cap:

1. Write the change record's `launching` state and invocation number 1 (`references/team-run-state.md`), **then** **Start** the worker with:

   ```
   Use the dev skill for <feat-name>, invocation 1, and run it to the end without pausing for confirmation. The repository's main checkout is <absolute path>; find or create this change's worktree through dev's pickup route and references/lifecycle.md entry detection.

   <the run's brief, verbatim>

   <every user instruction on unsigned commits or a push fallback, quoted with its source; omit this line when there is none>

   This run is under team, unattended. Follow Headless sessions in dev's host-adapters reference, so your final message always ends this invocation: do not deliver your final report while a role, review or waiter is outstanding. A role whose spawn returned before its report stays outstanding until its completion notification arrives. On Claude Code, if receiving that notification requires yielding the turn, send an interim waiting message naming the role, then resume on its completion; do not emit a TEAM handoff or spawn a replacement meanwhile. Spawn sub-agents for the roles as dev describes. On either host, record every nested role ID and await its terminal report; include the IDs, terminal completion/stop evidence and any owned process cleanup in your handoff. Verify each through the host adapter, using legacy closure only when preflight established that it is required. An unconfirmed stop ends your run with BLOCKED unavailable: agent stop verification. Stop only for something neither the brief nor the change folder covers: an architectural decision, work outside the scope, a destructive step. Never merge: team merges after its own check, then invokes you again. A denied or unavailable operation ends your run with a BLOCKED line; never work around it. A push fallback or unsigned commits that the user's instructions allow, applied only as dev's Gotchas say, are not a workaround. Put any lesson statements that Lessons at handoff in dev's lifecycle reference calls for in your final message, above its last line; do not load the learn skill or write to the learning inbox, even where other instructions ask for it. End your final message with exactly one line, ending in this invocation's number:
   TEAM: MERGE-READY <PR URL> <head SHA> <ledger path> #<i>
   TEAM: DONE <PR URL> merged #<i>   (only when every layer in issues.md is merged and closed out, and its cleanup finished)
   TEAM: BLOCKED cleanup: <what remains> #<i>
   TEAM: BLOCKED needs approval: <operation> #<i>
   TEAM: BLOCKED needs decision: <question> #<i>
   TEAM: BLOCKED unavailable: <capability> #<i>
   TEAM: BLOCKED <one-sentence reason> #<i>
   ```

2. Record the agent ID and `running`.
3. On Claude Code, arm the first heartbeat before ending the turn, so stall checks run even if no worker ever completes. A failed arm follows the same rule as in step 5: retry once, then stop and hold every live change and end the run.

### 5. Supervise

Each wake (a completion, the heartbeat, or a `wait_agent` return) is one pass over every live change. On Codex, when only `merge-pending` handoffs remain and no child is running, wait 10 minutes with a long-running command before the next pass, so deferred gates don't spin. On Claude Code, record the heartbeat's task ID and re-arm it as the pass's last step, only once it has fired, failed or been cancelled; an arm that fails is retried once in the same pass. A second failure ends the run: **Stop** every live worker, hold every change that was live (stopped, or `stop unconfirmed` where the host can't show it stopped, including its roles), then report and release the lock as in step 6, its lesson capture included. For each change:

| Result | Do |
|---|---|
| Still working | **Check** for progress. Something moved: record it and the time. Idle (measured from the recorded time) 20 minutes: tell the user what was observed; idleness alone proves no waiting permission prompt. Idle 30 minutes on Claude Code: **Stop** it, and hold it once the host shows it stopped (or hold it as "stop unconfirmed"). On Codex, idleness is reported at 30 and 60 minutes and never stopped, since evaluator and review waits look idle there. |
| Permission request rejected immediately | Follow dev's host adapter's Background permission results: preserve the operation and denial reason; the worker reports `BLOCKED unavailable` without a prompt timeout or retry. Process its current `TEAM:` handoff under the BLOCKED row and normal finalization checks; rejection alone proves no agent stopped. |
| A permission prompt is actually observed pending through the current host and delegation path | That observation verifies waiting for this request; no separate host-wide proof is needed. Never answer it. Tell the user. Still unanswered after 30 minutes: **Stop** it where the host can, record `blocked: permission prompt unanswered`, and hold it. Unknown host behavior stays unknown; use the host adapter rather than assuming either waiting or rejection. |
| Final result while a sync is pending | Non-final checks and interim outstanding-role waits follow the still-working rules, preserving the sync record, invocation number, worker slot and idle clock; only observed progress updates the clock. For a final result, handle the sync first (`references/team-run-state.md`, Sync record): retire it only on the matching `MERGE-READY` with a verified pushed head, then run the merge gate; anything else holds the change. A `needs decision` question goes verbatim into the hold and the report: the user clears the hold, then answers in a new run. |
| `MERGE-READY` | Run `references/team-merge-gate.md`. Five outcomes: **merged** (it re-invokes the worker for close-out; state `merged`, still live); **re-invoked** (a sync or re-evaluation; state `running`, still live); **deferred** (a base read or other gate to retry; state `merge-pending`, the handoff stays queued and the gate runs again next pass, worker kept); **refused** (a terminal reason: the policy forbids it, the sync limit, a rejected merge call; final as `merge-ready (<reason>)`); **held** (a merge readback that doesn't verify; hold written, final). |
| `DONE … merged` | `DONE` means every layer is finished, not one PR. Verify it against a pinned default tip: `git fetch origin`, then `origin/<default>` must equal `gh api repos/<owner>/<repo>/git/ref/heads/<default> --jq .object.sha`, as in the merge gate. Every layer in the change's `issues.md` maps to a PR that merged into the default branch (`gh api repos/<owner>/<repo>/pulls/<n>`: `merged: true`, `base.ref` the default branch, and its `merge_commit_sha` an ancestor of that tip) and a closed issue, the change folder is archived at that tip, and cleanup finished: for every layer branch, no entry in `git worktree list --porcelain` and no `refs/heads/<branch>` locally (`git show-ref --verify`) or in the PR's head repository (`gh api repos/<head.repo.full_name>/git/matching-refs/heads/<head.ref>` lists no exact match). Any layer still open, or anything here that can't be read or mapped: record `blocked: done not verified` and hold, without starting dependents. Verified: finalize it as `done` (below); start whatever it unblocked. |
| `BLOCKED cleanup` | Record `blocked: cleanup: <what remains>` and hold it, without trying to finish the cleanup or starting dependents. |
| `BLOCKED needs decision` | Finalize it as `blocked: needs decision: <question>`, with the question verbatim, and keep supervising the others. Do not end a native Codex run to wait for the answer while workers remain active; follow the host adapter’s wait contract. The report asks the question, and the user's answer goes in the request for a new run, whose brief carries it to the worker. |
| `BLOCKED needs approval` / `unavailable` / other | Finalize it with the operation or reason verbatim. Never re-invoke it in this run, retry the denied operation or widen permissions as a workaround. Report what needs resolution before the user starts a new run. |
| Claude Code interim waiting message without a current `TEAM:` line, naming an outstanding nested role | Treat as still working under the same invocation. Keep its slot and heartbeat, check progress under the existing idle limits, and wait for its resumed report. Never Continue it merely for yielding or reset the idle clock just because another waiting message arrived. |
| Final message with no current `TEAM:` line (and no outstanding-role wait) | `team` can't tell how far it got, so it is never re-invoked: record `blocked: no verifiable handoff` (with any denied or failed operation it shows) and hold it. |
| Ended by the host (watchdog, error) | `stalled`, held. |

A stopped, stalled or held change is never restarted, nudged or reassigned.

**Finalizing.** A final state is written last. Verify the worker and every recorded role either completed or were confirmed stopped, and any owned processes were cleaned up, using dev’s host adapter. A verified stop proves capacity retirement only: successful evaluation and valid handoffs are still required, and existing timeout, stalled or interrupted-run holds remain. On a backend whose preflight proved completed contexts release capacity, no close or interrupt is needed for completed agents. On a legacy backend requiring closure, close them and verify it. If any known agent has neither confirmed completion nor a verified stop, or process cleanup or capacity is unconfirmed, hold the change and keep counting it against the concurrency cap. On either host, any worker not shown terminal (completed or stopped), including one whose Start or Continue could not be confirmed, holds its slot; if no slot can be shown free, launch nothing more, and keep supervising the workers still live until step 6 applies. A record that isn't final at a later run's start is held. A worker stopped on a timeout, or ended as `no verifiable handoff`, `stalled` or `BLOCKED unavailable: agent stop verification`, may still have roles running or holding slots, so it is held: **Stop** it and every role the host can show, and unless all are shown stopped, record `stop unconfirmed` in the hold, which keeps the slot and stops later runs before any probe.

### 6. Report

When nothing is live and nothing more can start: stop the outstanding heartbeat, remove the run lock, and report one row per change: feat-name, PR, `merged` / `merge-ready (<reason>)` / `blocked: <reason>` / `stalled` / `held: <reason>` / `not started: <why>`, each with its agent ID. Name the operations preflight couldn't prove (PR writes, tracker writes, merge rights), and the residual merge race when the repository doesn't require up-to-date branches.

The report ends the run with Lessons at handoff (`references/lifecycle.md`): repeat every lesson statement the coordinators returned beside your own. That section alone decides whether and when to call `learn`.

## Gotchas

- **Never hand one worker several changes.** One change per coordinator is the whole design; batching them into one `dev` run is the context blow-up this playbook exists to avoid.
- **No `name` on Claude Code spawns.** With agent teams enabled, a named `Agent` call can start a teammate instead of a subagent, which completes and shuts down differently.
- **`idle` is not done.** A worker that ended its turn mid-run looks exactly like one that finished; only the `TEAM:` line with the latest invocation number establishes a handoff. An explicit interim nested-role wait stays running under the existing idle limits.
- **Never infer that a lock, a launch or a worker is gone.** An old lock, a `launching` record with no agent ID, or a worker the host doesn't show stopped is the user's to check.
- **A permission request may already be rejected.** Preserve its actual result; the observed Claude Code background rejection yields `BLOCKED unavailable`, not a 30-minute prompt wait. Never answer another agent's prompt; an actually observed pending prompt verifies waiting for that request on the current delegation path and uses the waiting path (dev's host adapter).
- **Wave labels never go in PR titles.** Each worker titles its own PR using the repository conventions; a wave or batch number in a title links the squash commit to an unrelated issue.
- **A long evaluation can look like a stall.** Workers follow the headless rules, so a Claude Code worker waits on its evaluator in the foreground and shows no progress meanwhile. One that passes the 30-minute idle limit is stopped and held, and the user decides what happens next.
- **Merging is still per repository.** `team` grants no merge permission the repository's Merge policy doesn't; without one, every PR stops at merge-ready and the report says so.
