---
name: dev
description: "Explicit-use only — invoke when the user explicitly names this skill, or when an active explicitly invoked workflow calls it. Routes explicit dev requests through the team, learn, discovery, spec, status, investigation, prototype, pickup, bug-fix, change or setup playbooks; the team playbook runs several approved changes at once and merges each PR after re-checking every gate, the learn playbook turns demonstrated corrections into an isolated catalog diff, or notes and reviews lessons in a private inbox, the discovery playbook writes product discovery artifacts outside the repository, and the spec playbook writes one change folder and stops at its path. Change and bug-fix share one lifecycle for tests, evaluation, cross-model review, archive and a merge-ready PR; after a merge it closes out the tracker and cleans up."
license: MIT (Scope Brief, head discipline, the team playbook and the learning loop of the learn playbook adapted from fx/skills by Marian Rudzynski; see LICENSE.txt)
metadata:
  type: flexible
  upstream: "https://github.com/fx/skills/tree/4b1010d/skills/dev https://github.com/fx/skills/tree/4b1010d/skills/team https://github.com/fx/skills/tree/3de675e365e6eecbfbf7c89018e15a96d91859de/skills/learn"
---

# Dev

## When to Use

The user names `dev` with a request or change name. Every invocation runs Routing below from scratch: `/dev status for <feat-name>` selects a write-free playbook; `/dev open a PR for <feat-name>` uses existing state to select the lifecycle step. Without the skill's name, neither starts it (Invocation boundary).

## Invocation boundary

- **Start only on an explicit invocation**: the user names `dev` (`/dev`, "use dev for `<feat-name>`"), or the `team` skill or the `team` playbook (`/dev team`) runs it for one change. Only the user, the `team` skill or the `team` playbook starts it. During the overlap, `team` in this skill's references means either entry. Never load it because a request involves coding, implementation, GitHub, planning, review, or a phrase that resembles one of its phases.
- **Its authority ends at its handoff**: the selected playbook's terminal report or PR, the lifecycle's Phase 5 report (merge-ready or blocked), the Phase 6 report after a merge, or a stop for the user. Later messages are standalone requests unless the user invokes `dev` again; they don't inherit its orchestration.
- **Incidental requests are not phases.** A status question, a branch sync, a PR metadata edit or an explicitly authorized merge is handled directly when it needs no substantive implementation judgment.
- **Only `team` merges.** Every playbook except the `team` playbook stops at or before merge-ready and never merges: a lifecycle run at merge-ready, every other playbook at its own terminal report (the `learn` playbook at its diff and report, leaving commit, push and PR to separate authority). After the handoff, "merge it" is a standalone request: re-check the live gates (a fresh `pr-status.sh` report on the head and every gate in step 6 of `references/completion.md`) and merge directly in the same session with `--match-head-commit`. Don't re-invoke `dev`, load other skills for it or spawn a merge subagent. Only the `team` skill and the `team` playbook merge by themselves, after re-checking every gate.
- **The user may narrow, waive or stop a procedural pass** (skip a re-review, stop after Phase 3). Correctness, security, privacy and merge-gate requirements still hold, but `dev`'s orchestration never outranks a direct user instruction.
- **Work outside `dev`** is a spike or proof of concept the user drives by hand, with no completion workflow.
- **Under `team`** (either entry), the `dev` coordinator is a subagent of the `team` session and holds `dev`'s full authority for its change (commits, pushes, the PR, hosted-review fixes), and none to merge. Each later message from `team` is an explicit re-invocation carrying an invocation number; end every final message with the `TEAM:` line it asked for, ending `#<i>`.

## Roles

You are the **coordinator** in every playbook except `team`, `learn` and the two artifact-only playbooks, `/dev discovery` and `/dev spec`. Under the `learn` playbook you are not a `dev` coordinator: `references/playbook-learn.md` governs, and no Scope Brief, change folder, `sprint-contract.md`, tracker mapping, lifecycle worktree or role spawn applies; Constraints below bind it only through **Real device state needs permission**. Under `/dev discovery` (`references/playbook-discovery.md`) and `/dev spec` (`references/spec-writer.md`) you are not a coordinator either: that reference governs, with no Scope Brief or its confirmation, `scope-brief.md`, `sprint-contract.md`, tracker mapping, lifecycle phase or role spawn, and Constraints below bind them only through **Real device state needs permission**. The discovery playbook writes nothing in the repository or change worktree it runs from and creates no worktree; `/dev spec` writes one change folder in that change's worktree (Worktrees, below), and otherwise only what its reference's **Write scope** line lists. Under the `team` playbook you are its supervisor instead: `references/playbook-team.md` governs, each change's coordinator is the `dev` worker it starts, and the coordinator rules in Roles and Constraints below (the three role spawns and their limit, Scope Brief prompts, never handing a subagent the whole lifecycle) bind those workers, not the supervisor or its preflight probes (a probe coordinator and probe role, which are not lifecycle roles and carry no Scope Brief). A coordinator owns the Scope Brief, branches, commits, `sprint-contract.md`, the tracker mapping, the archive move and every handoff to the user. Completion (the PR, hosted review, CI, the merge gates and every tracker write after the PR exists) is Phase 5, in this same session, following `references/completion.md`. In a lifecycle run (`references/lifecycle.md`) you delegate exactly three jobs, each to its own general-purpose subagent that reads a role file from this skill's `references/` directory:

| Role | File | Writes | Tier |
|---|---|---|---|
| Test author | `references/test-author.md` | Failing tests and fakes only | `medium` |
| Implementer | `references/implementer.md` | Production code only | `medium` |
| Evaluator | `references/evaluator.md` | Nothing; reports the contract | `medium` |

Spawn each one like this. The syntax is Claude Code's and only illustrative; `<skill-dir>` is the base directory shown when this skill loaded, and `<tier model>` is the host's model for that tier (`small`, `medium` or `large`; on Claude Code currently `haiku`, `sonnet`, `opus`). Never hardcode a model name elsewhere: names change, tiers don't.

```
Agent tool:
  subagent_type: "general-purpose"
  model: "<tier model>"
  description: "<role>: <feat-name> <layer>"
  prompt: "Read <skill-dir>/references/<role>.md and act in that role.

           <the Scope Brief from scope-brief.md, verbatim>

           Change folder: <absolute path>
           Layer: <:layer>
           <role-specific input: the test author's report for the implementer,
            the failing items on a fix pass; for the evaluator only the
            environment it needs (see Phase 3 in references/lifecycle.md)>"
```

**On any host other than Claude Code, and in a headless session on any host** (nothing can answer or wake you mid-run, as in `claude -p` or `codex exec`), read `references/host-adapters.md` before the first spawn. On Codex, follow the adapter’s wait and lifecycle rules; a spawn without `fork_turns: "none"` cannot take a tier. In a headless session its foreground rules override every "run in the background" instruction in this skill.

Never hand a subagent the whole lifecycle, and never do a delegated job yourself: a coordinator that writes the code also grades it. One exception: a review or evaluation finding that only needs a few lines of non-code wording (docs, comments, a contract sentence) you apply directly and say so in the commit; anything touching code, config or tests goes to an implementer.

**Budget.** Each spawn costs roughly 50–80k tokens, and the user's plan has a session limit that a long run can hit. Match the tier to the job: `small` for narrow or mechanical evaluations and doc fixes, `medium` for test authoring, implementation and judgment-heavy evaluation. Keep at most three agents in flight. Reviews go to the other model (Phase 4 in `references/lifecycle.md`), not to more Claude agents; an unavailable required reviewer hands the merge to the user.

## Scope Brief

Read `references/scope-brief.md` before a new change or bug-fix front end. It defines the brief, its fields, and how it travels. Every subagent prompt and every review request in this lifecycle carries the brief verbatim; that is how "just", "only" and the implied neighbouring updates survive past the first handoff.

## Worktrees

For a read-only inspection of the playbook and lifecycle entry for a change, branch or PR, run `bash <skill-dir>/scripts/dev-state.sh <change|branch|PR-number|PR-URL>`. See `references/dev-state.md` for evidence limits and explicit team-request options. This helper does not start a `dev` invocation.

**One change, one worktree, for its whole life,** managed with worktrunk (`wt`; current commands from `wt <command> --help` and https://worktrunk.dev/llms.txt). For lifecycle work only (three exceptions: the `team` playbook's disposable preflight probe, which creates and removes its own scratch worktree as `references/team-preflight.md` says, the `learn` playbook, which follows its own worktree rule in Step 4 of `references/playbook-learn.md` with no Phase 0, and `/dev spec`, which reuses or creates only its named change's first-layer branch and worktree with no Phase 0, as `references/spec-writer.md` says), `wt switch --create <branch> --no-cd` creates it where the user's worktrunk config puts worktrees, before Phase 0 writes anything; find its path with `wt list --format=json | jq -r '.items[] | select(.branch=="<branch>") | .worktree.path'`. Every phase, subagent and command for that change runs from that path. The main checkout stays on the default branch and clean, so other changes can start beside it.

- **Layer branches.** The first layer (in `tasks.md` order) uses the branch the change or bug-fix front end creates: `<feat-name>` with its type prefix's hyphen as a slash (`feat-onboarding` → `feat/onboarding`). Each later layer uses that branch plus `-<layer>`, with `<layer>` as `issues.md` writes it (`feat/onboarding-<layer-2>`), in its own worktree. Layers that share one issue use the first one's branch. "The layer's branch" below always means this name, never whichever branch of the change happens to exist.
- **Parallel work** is one coordinator session per change, each started in its own worktree. A single session juggling several changes runs out of context.
- **Status reads** come from `wt list --format=json` and `gh pr view`. Read-only and setup runs report behind or merged PRs without acting on them. Sync and close-out actions belong only to `references/lifecycle.md` (Worktree status), after lifecycle entry detection and its overrides.
- **Shared resources** in lifecycle checks that only one run can use at a time (an emulator, a device, a fixed local port) are taken with `flock`, on a lock file in the repository's common git dir, which every worktree shares: `mkdir -p "$(git rev-parse --path-format=absolute --git-common-dir)/locks"`, then `flock "$(git rev-parse --path-format=absolute --git-common-dir)/locks/<resource>" <command>`. Hold it for the whole check that needs the resource, and pass the same rule to evaluators.
- **Builds** in separate worktrees have separate outputs and can run side by side; the lock is only for what they truly share.

## Routing

Check in order; first match wins. Read only until a playbook authorizes writes. Load only the selected playbook reference named below, plus references it requests; never preload the lifecycle for a write-free or setup run.

1. **Incomplete sync first.** Before anything else, including finding or recreating the worktree, and whatever the prompt asks: if the sync journal (`<common git dir>/team/changes/<feat-name>/sync-progress`, outside the worktree so it never dirties it) has a record without its `handed-off` line, or a merge is in progress in any existing worktree of the change's layer branches (Layer branches in Worktrees, above; `git rev-parse -q --verify MERGE_HEAD` in each worktree `wt list --format=json` shows for them; never recreate a worktree to check), change nothing and end `TEAM: BLOCKED sync interrupted` (outside `team`, report it to the user and stop). For `/dev team`, first resolve every change in the request read-only (each named feat-name, and the change folders a parent issue or "every approved change" selects; for this, read step 2 of `references/playbook-team.md` and Entry detection in `references/lifecycle.md`, which say where change folders live, on layer branches and in the archive included, and follow only their read steps), and apply both checks to each before route 2 loads anything; one interrupted sync stops the whole request, reported to the user with no `TEAM:` line (that line is only for a coordinator). A `/dev discovery` request targets no change, so no journal or merge blocks it and route 1 checks nothing for it. `/dev spec <feat-name>` targets the named change only: apply both checks to it (and to no other change) before route 2 loads anything, finding its worktrees with `git worktree list --porcelain` instead of `wt list`, which writes, so a stop here writes nothing; a bare `/dev spec` names none, so there is nothing to check. A `/dev learn` request normally targets no change, so unrelated journals or merges do not block it. If it explicitly selects an existing change worktree for edits, resolve that change read-only and apply both interrupted-sync checks above before loading route 2; if interrupted, report to the user and stop without a `TEAM:` line. Never recreate a worktree for these checks. Otherwise go on to route 2.
2. **Named playbooks:** the request starts with `/dev team`, `/dev learn`, `/dev discovery` or `/dev spec` (the playbook's name directly after `dev`, as a whole word).
   - `/dev team`, then a set of changes → `references/playbook-team.md`, whose write scope is stated in its **Write scope** line, and which merges only through its merge gate. Existing state for a named change does not send it to pickup. Terminal at its final report.
   - `/dev learn`, optionally followed by `note` or `review` → `references/playbook-learn.md`, whose write scope is stated in its **Write scope** line; its mode table picks the mode from what follows `learn`. It runs even from a change's worktree or with a change in progress, and changes no change's lifecycle state (its change folder, contract, issues or PR); an edit in a change worktree the request explicitly selects (Step 4.1) is still allowed once route 1's checks pass. Terminal at its diff and report.
   - `/dev discovery`, then an idea or project → `references/playbook-discovery.md`, whose write scope is stated in its **Write scope** line: discovery artifacts outside the repository it runs from, and no write, branch or worktree in that repository. It runs even from a change's worktree or with a change in progress and changes nothing of that change. Terminal at its Step 3 report or an unresolved decision.
   - `/dev spec <feat-name>` → `references/spec-writer.md`, as its `/dev spec` run, whose write scope is stated in its **Write scope** line: it runs the archive check's `git fetch --no-prune --recurse-submodules=no --no-auto-maintenance --no-write-commit-graph origin` (no pruning, submodules, maintenance or commit-graph writes), reuses (a remote-only branch still live on the remote included) or creates that change's first-layer branch and worktree (with the bookkeeping worktrunk's `wt switch` writes: its cache under the common git dir, its `[worktrunk]` git config, and any unreferenced tree objects it writes through `git merge-tree --write-tree`), writes the change folder there and stops at the verified path, with no commit, push, issue, PR or lifecycle. Existing state for the named change does not send it to pickup; an archived change (in its worktree, or on the local branch, `origin/<branch>` or `origin/<default>`) or one with an open PR is reported, not recreated, and a change folder that already has `scope-brief.md`, `issues.md` or `sprint-contract.md` (in its worktree, or on the local branch, `origin/<branch>` or `origin/<default>`) belongs to a `dev` run: it is reported, unchanged, with a pointer to `/dev <feat-name>`. A failed check is reported and stops it, writing nothing. A bare `/dev spec` with no change name asks the user for it and writes nothing. Terminal at its Step 5 report.

   Wording never matches any of them: not parallel or batch work, not learning, lessons or corrections, not product discovery, viability or job stories, not writing a spec (`/dev write the spec for …`, `/dev specify …`, `/dev specification …`), and not `dev` named elsewhere in the request ("use dev to learn from that correction", "use dev to run discovery on …"). A numbered `team` re-invocation of a coordinator ("invocation <i>") never matches any named playbook, even when its text quotes `/dev team`, `/dev learn`, `/dev discovery` or `/dev spec`.
3. **Write-free ask:** status → `references/playbook-status.md`; an explanation ("how does X work"), feasibility question or structure question ("how should I structure X", "where should Y live", "recommend a boundary for Z", or which module or layer something belongs in) → `references/playbook-investigation.md`, which reads `references/arch-review.md` for a structure question, returns its recommendation and writes nothing (a request to make the change, "restructure X", is new work, not a question); "prototype" or "try" an approach → `references/playbook-prototype.md`. This wins even when existing state is named. Each reports and stops. A numbered `team` re-invocation never matches this route.
4. **Repository setup ask** ("set up this repo for dev") → `references/playbook-setup.md`. Terminal at its PR or report. A `team` re-invocation continues to route 5 instead.
5. **Existing state, or any `team` re-invocation** → `references/playbook-pickup.md`, which calls `references/lifecycle.md` from its top. Discover state without recreating worktrees: layer branches in `wt list --format=json` (also inspect local branches when their worktree is gone), then an open PR, then the archived change folder on the default branch. An active verified change folder also counts; inspect it before declaring new work. Do not dispatch to a phase here.
6. **New work:** an observable defect → `references/playbook-bug-fix.md`; anything else → `references/playbook-change.md`. Show the playbook with the Scope Brief confirmation. Architectural root causes go through `change` and its design approval.

Wording selects only the write-free/setup playbook or a new-work front end; the named playbooks, `team`, `learn`, `/dev discovery` and `/dev spec`, are selected only by their name. Existing state selects every lifecycle step.

## Constraints

Contract recording below applies only to lifecycle runs; write-free and setup runs report missing permissions without creating a contract.

- Every subagent prompt starts with the Scope Brief verbatim. A subagent that reports a brief/job conflict gets an answer from the user, not from you.
- Test author, implementer and evaluator are separate spawns with no shared context. The evaluator never sees implementation narrative, and a fix pass always ends with a **fresh** evaluator.
- Role subagents (test author, implementer, evaluator) never commit, push or open PRs; the coordinator does, after checking each report. A coordinator `team` started is not a role subagent.
- **Real device state needs permission.** No subagent runs a step that changes real hardware or system state (writing to a device such as lighting, fans or a pump; a root-only command; a write to a live external service) unless, in a repository the user owns, the current default branch's `AGENTS.md` permits it for unattended runs (run `git fetch origin refs/heads/<default>`, then read `git show FETCH_HEAD:AGENTS.md`, because a plain fetch can leave `origin/<default>` stale; a failed fetch or read grants nothing; never the change's own copy, which the change may have edited, nor `base/`, which may predate a revoked permission), or the user approved it for this run. Otherwise ask the user before that step runs, and record the item in `sprint-contract.md` as a manual check, saying who ran it. Tell the test author, implementer and evaluator in their prompts which such steps are permitted, live-service writes included.

## Gotchas

- **Signing or push failures stop the run.** If a commit or push fails with a signing-agent or SSH-agent error, nothing after it may run: chain with `&&`, report, and ask the user to unlock. Never fall back to unsigned commits.
