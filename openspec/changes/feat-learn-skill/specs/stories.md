# Specs: Standalone learn skill

## Story 1
When I have a correction or recorded lessons to apply, I want to type `/learn`, so I can teach the catalog without going through `dev`.

### Acceptance criteria
- [ ] `skills/learn/` is an explicit-use skill with `/learn`, `/learn note` and `/learn review`, keeping the write scope, steps, inbox format and status rules the `dev` playbook had.
- [ ] It carries the fx/skills MIT notice, names it in `license:` and pins `metadata.upstream`; `dev` no longer claims the learning loop.
- [ ] `dev` has no `learn` playbook, route, role or worktree exception, and nothing outside `openspec/` names `playbook-learn`.
- [ ] `dev`'s `references/learn-inbox.md` is only a stub pointing at `learn`'s record format, until the global instructions are repointed.
- [ ] `/dev learn ...` writes nothing and starts no change; it tells the user to run `/learn`.

## Story 2
When a `dev` lifecycle run reaches its handoff and showed a correction to a catalog skill, I want it recorded in my inbox, so I can apply it later in a batch.

### Acceptance criteria
- [ ] The last step of an invocation ending at Phase 5 (merge-ready or blocked) or Phase 6 records the lessons not yet captured, through `learn` in note mode (except as below, where the result could not be shown first).
- [ ] A run that showed none loads nothing, reads no inbox and says nothing about it.
- [ ] A called note writes one record per lesson, asks no question, and makes no catalog edit, worktree, commit or PR.
- [ ] The result and each lesson statement reach the user before `learn` is loaded or anything is written; a failed, refused or unanswered step changes neither the outcome nor any gate. Where nothing can reach the user before the final message, nothing is loaded or written and the statements are reported as unrecorded.
- [ ] An event the session already recorded (a direct write at the time of the correction, or an earlier handoff) is not written again; the same mistake happening again is a new record.
- [ ] No lesson text goes into the repository, a PR, an issue, run state or another service.

## Story 3
When `/dev team` runs several changes, I want their lessons recorded too, so unattended runs teach the catalog without stalling a change.

### Acceptance criteria
- [ ] A coordinator whose invocation ends at Phase 5 or Phase 6 states each lesson it saw itself (not one its brief carried) in its handoff, above the `TEAM:` line (earlier stops capture nothing, as the design says), which stays last; it loads no `learn` and never touches the inbox, so the capture adds no tool call to a worker.
- [ ] The supervisor's final report repeats every statement its coordinators returned, then records them and its own through `learn`.
- [ ] No capture step turns a result into `BLOCKED` or holds a change.

## Story 4
When a workflow calls `learn`, I want it limited to note mode, so no run edits my catalog on its own.

### Acceptance criteria
- [ ] `learn` states that a calling workflow gets note mode only; default and review modes need the user's own invocation.
- [ ] `learn` states that its rules end at its report, and the calling workflow's authority gains only the inbox records.
