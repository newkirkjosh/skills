# Design: `learn` as its own skill, called at workflow handoffs

## Decision
Where the learning procedure lives, and who records a run's lessons when `dev` or `team` ends.

Fixed by the owner: `/learn` is its own explicit-use skill, and a workflow runs `learn note` at its handoff (records only, no catalog edit).

## Current responsibilities (read in this worktree)

| Part | Today | Problem |
|---|---|---|
| `dev/references/playbook-learn.md` (151 lines, about 5,000 tokens) | default, note and review modes | reachable only as `/dev learn`; not a `dev` coordinator run, so `SKILL.md` carries an exception for it in Roles, Worktrees and routes 1 and 2 |
| `dev/references/learn-inbox.md` | record format, location and status rules | also named by the global instructions |
| lifecycle Phase 5/6, `team` step 6 | report and stop | no capture step; lessons are recorded only when the user corrects something in the moment |

## Options for the capture step

| | A: every session calls `learn` and writes at its own handoff | B: only the session that reports to the user calls `learn`; a `team` coordinator states its lessons in its handoff | C: `dev` writes records itself from `learn`'s inbox reference |
|---|---|---|---|
| Simplicity | workers need permission exceptions and failure fallbacks | workers add a few lines of text, nothing else | no skill load, but note rules exist twice |
| Testability | permission behaviour differs by host | one writing path | two paths to keep in step |
| Scalability | many writers on one inbox | one writer per run | many writers |
| Failure mode | a skill load or inbox write that waits on a prompt stops and holds a worker | a worker's lessons are lost if the run dies before its report | as A |
| Owner's request | calls `learn` | calls `learn` at each handoff that reaches the user | does not call `learn` |

## Recommendation: B

### Boundaries
- **`learn` owns recording:** modes, record format, location refusal, duplicates, and what a called note may do.
- **`dev` owns when and what counts:** one section in `lifecycle.md` ("Lessons at handoff"), which Phase 5, Phase 6 and `team` point to. `dev` depends on `learn` by name; `learn` cites `dev` only for convention learning (`cross-review.md`, by name, no copy).

### Rules for the capture step
1. **When.** The last step of each invocation that ends at Phase 5 (merge-ready or blocked), Phase 6 or `team`'s step 6, covering lessons not yet captured. A Phase 6 that moves on to the next layer is not an end.
2. **What counts.** The run showed that a catalog skill behaved wrongly: the user corrected it, or an observed outcome shows its instruction or a missing step caused the mistake. Findings about the change's own work, outages and unverified suspicions don't count. None means nothing is loaded, read or said.
3. **A lesson statement** is five plain items: the skill and its decision, what happened, the evidence, what should change, and the source (the change or PR). Writing one needs no other skill.
4. **A `team` coordinator** only puts its lesson statements in its handoff, above the `TEAM:` line. It doesn't load `learn` or touch the inbox, not even for a correction-time write other instructions ask for. Its capture step adds text and no tool call. It states no lesson for a correction its brief or prompt carried: that one is the supervisor's, which saw it first.
5. **The session that reports to the user** (a `dev` run the user started, or the `team` supervisor) first gives its full result and every lesson statement, its own and its coordinators', then calls `learn` in note mode, then ends with the outcome in one line and the record names. Where nothing reaches the user before the final message (a headless session, or a front end that collapses mid-turn text with no way to send it), it doesn't call `learn`: it ends with the result and the statements, marked unrecorded (added in implementation review).
6. **Called note.** Note mode only. One record per statement, no questions: what neither the statement nor the conversation shows is left empty, or `unestablished` for a cause. No catalog edit, worktree, commit or PR.
7. **Once per event.** A session states only events it saw happen in its own run (or, for the supervisor, that a coordinator stated), never one it read about in a file, brief or record. It skips an event it already recorded: at an earlier handoff, or by the direct write the global instructions make at correction time. Its own context identifies the event, so records are not compared to decide this. The same mistake happening again is a new event, written with `Related`, as note mode already does.
8. **Never changes a result.** The call comes after every gate is decided and the result is reported. A `learn` that can't be loaded, a missing or refused inbox, or a denied or failed write is one closing line: the user already has the statements and can run `/learn note`.

**Privacy.** A statement or record goes only to the inbox, the supervisor and the user: never into the repository, a commit, a PR, an issue, run state or any other service. A report never gives the inbox path.

**Loading.** By name (`learn`). On a host with no skill tool, or before `install.sh` has linked it, read `../learn/SKILL.md` beside `dev`'s real directory.

### Skill layout
```
skills/learn/
├── SKILL.md               write scope, mode table, Steps 1-7, note mode (called or not), gotchas
├── references/review.md   review mode, loaded only by /learn review
├── references/inbox.md    moved learn-inbox.md
└── LICENSE.txt            fx/skills MIT notice
```
Review mode moves to a reference because the whole playbook is already at the catalog's body budget (about 5,000 tokens) before the new caller rules, and every called note would load it. The text moves unchanged apart from names and paths. `inbox.md` is the name the skill used before #58. `metadata.upstream` pins fx/skills `learn` at `178c4d625c761513f5b7c3b19973e547178a8586`; no new upstream text is imported (its duvet and `npx skills` guidance don't apply here).

### `/dev learn` after removal
Without a rule, `/dev learn review` falls to route 6 and looks like new work. Route 2 keeps one write-free stop: `/dev learn` says to run `/learn` and ends. It loads nothing. Alternative: no stop, relying on the Scope Brief confirmation to catch it.

### Rollout
1. Merge; the main checkout updates.
2. The owner runs `scripts/install.sh` (links `learn`).
3. Dotfiles PR points Skill Learnings at `learn`'s `references/inbox.md` and `/learn review`.
4. A follow-up change deletes the stub below.

The global instructions name `dev`'s `references/learn-inbox.md` until step 3, so that path stays as a two-line stub pointing at `learn`'s `references/inbox.md` (no copied rules). A correction made in the window is still recorded in the right format. Merge when no `/dev learn review` is in flight: it reads `playbook-learn.md`, which this change removes.

## Sacrificed
- `dev` now depends on a second skill at its handoff, and a run with a lesson loads about 4,000 more tokens.
- A `team` coordinator doesn't call `learn` itself; its supervisor records for it, from its statement.
- A `team` run that dies before its report records no worker lessons; a stopped or held worker returns none.
- In a session the user is attending, a permission prompt for the load or write can leave the turn open. The result and statements are already shown and nothing waits on the step, so no skip mechanism is added.
- Lessons from stops other than Phase 5, Phase 6 and `team`'s report (a failed evaluation, an unconverged review) are not captured automatically.
- Whether a run "showed a lesson" is the agent's judgment; no check can decide it.

A would be preferable if every host gave workers unprompted access to the skill and the inbox; preflight doesn't prove that today.

## YAGNI
No end-of-run capture for the `review`, `spec`, `discovery`, `setup` or write-free playbooks: not requested.
