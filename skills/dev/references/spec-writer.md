# Spec Writer

**Write scope:** one change folder, `openspec/changes/<feat-name>/` in that change's worktree: `proposal.md`, `specs/<capability>/spec.md` (one per capability; a legacy folder keeps its `specs/stories.md`), `design.md` and `tasks.md`, plus the archive action (merge, then move) when `dev` instructs it, which also writes the living `openspec/specs/<capability>/spec.md` through `scripts/spec-coverage.py merge`. Never `scope-brief.md`, `issues.md` or `sprint-contract.md`, which other owners write, and no commit, push, issue, PR or tracker write of its own (a `dev` coordinator commits what it writes); under `/dev spec`, also creating or reusing that change's first-layer branch (with its upstream setting when it tracks `origin/<branch>`) and its worktree (with the reflogs git keeps for the refs and worktree it writes), worktrunk's own bookkeeping that `wt switch` updates (its cache under the common git dir, its `[worktrunk]` settings in the repository's git config, and any unreferenced tree objects it writes into the object store through `git merge-tree --write-tree`, which git's garbage collection later removes; `/dev spec` never runs `wt list`), and the `git -c core.hooksPath=/dev/null fetch --refmap= --no-prune --recurse-submodules=no --no-auto-maintenance --no-write-commit-graph origin '+refs/heads/*:refs/remotes/origin/*'` of its archive check, which stores the objects it downloads and updates remote-tracking refs (and their reflogs), the tags it follows and `FETCH_HEAD`, and nothing else (`--no-prune` overrides any `fetch.prune` or `fetch.pruneTags` setting, so no ref or tag is deleted; `--recurse-submodules=no` leaves submodules alone; `--no-auto-maintenance` and `--no-write-commit-graph` stop the repack and commit-graph writes a fetch can otherwise trigger; the explicit refspec with an empty `--refmap=` updates only `refs/remotes/origin/*`, whatever `remote.origin.fetch` maps, so a mirror-style setting can't overwrite a local branch; `core.hooksPath=/dev/null` keeps git hooks such as `reference-transaction` from running). The terminal report is Step 5's: the verified change-folder path, the files created or reused and any missing input, or, under `/dev spec`, the archived path, open PR, existing `scope-brief.md`, `issues.md` or `sprint-contract.md`, failed check, or destination resolving elsewhere that stopped it.

## When to Use

**Invoke for:**
- Starting work on a story group or change — `dev`'s `playbook-change.md` (step 2) reads this reference, `playbook-bug-fix.md` (step 4) uses its artifact formats, and the user runs `/dev spec <feat-name>` for the change folder alone
- Archiving a completed feature — "archive feat-X" (only when explicitly instructed by `dev`, as the last commit of the change's own PR, after its sprint contract and cross-model review are final)

**Explicit use only** — always an explicit act: `dev` reads it for a change it is running, or the user runs `/dev spec <feat-name>`, or `dev` matches a request to write the spec by task and the user confirms it. Its handoff is the verified artifact path, not an implementation or publication run; later requests do not inherit it.

**`/dev spec <feat-name>`** runs this reference alone, artifact only: no Scope Brief confirmation, `sprint-contract.md`, tracker mapping, role spawn or lifecycle phase, and `dev`'s route 1 has already checked the named change for an interrupted sync. A bare `/dev spec` with no change name asks the user for it and writes nothing.

**Before any `/dev spec` write**, resolve the change read-only; the fetch below is the only write before these checks, so "writing nothing" in each stop means nothing beyond the fetch's own named writes. After `git -c core.hooksPath=/dev/null fetch --refmap= --no-prune --recurse-submodules=no --no-auto-maintenance --no-write-commit-graph origin '+refs/heads/*:refs/remotes/origin/*'` (never a bare `git fetch origin`, which a `fetch.prune` setting turns into deleting refs and tags), `origin/<branch>` counts below, for the archive and ownership checks and for reattaching, only when the live remote has the branch (`git ls-remote --exit-code origin refs/heads/<branch>`: exit 2 means absent, any other non-zero is a failed check) and the tracking ref equals the SHA it prints; a live branch whose tracking ref is missing or different is a failed check, and a stale ref is ignored, not deleted. `origin/<default>` gets the same check, since the fetch can succeed without refreshing it (a narrowed refspec, a renamed default branch), except that absent is a failed check too. If `openspec/changes/archive/<feat-name>/` exists in the worktree `git worktree list --porcelain` shows for the change's first-layer branch (its `branch refs/heads/<branch>` entry; never `wt list`, which writes its cache and tree objects before a stop that must write nothing), or committed on the local branch, on `origin/<branch>` or on `origin/<default>` (for each of these refs that exists and, if under `origin/`, counts, `git ls-tree -d --full-tree <ref> openspec/changes/archive/<feat-name>`), or the change's first-layer branch has an open PR in this repository (`gh pr list --head <branch> --state open --json url,headRepository,headRepositoryOwner,isCrossRepository`, keeping only a PR whose URL is in this repository, which is not cross-repository and whose head repository, when given, is this repository, as `gh repo view --json nameWithOwner` names it: `--head` also returns same-name branches in forks, which belong to other changes), report that archived path and where it was found, or the PR and its change folder, and stop: `/dev spec` never recreates a folder, branch or worktree for a change that is archived or in review. Checking the first-layer branch is enough: a later layer's branch is created only after the previous layer's PR merged, and that PR archived the change folder on the default branch (`lifecycle.md` Phase 2 step 1 and Phase 4 step 4), so the archive check already stops `/dev spec` whenever a later layer exists. If the change folder already has `scope-brief.md`, `issues.md` or `sprint-contract.md` (in the worktree `git worktree list --porcelain` shows for the branch, or committed on the local branch, on `origin/<branch>` or on `origin/<default>`, the base a new branch starts from: for each of these refs that exists and, if under `origin/`, counts, `git ls-tree --full-tree --name-only <ref>` with the three file paths), it is a `dev` change run's folder, whose brief is saved only after any design approval and whose `issues.md` means that gate is past: report its path and stop, writing nothing, and point the user at `/dev <feat-name>`. If any of these checks fails to run (the fetch, `git ls-remote`, `gh pr list`, `gh repo view`, `git worktree list`, a ref or file read), report it and stop, writing nothing: an unread check grants nothing. An absent path or branch (`git ls-tree` printing nothing with exit 0, `git rev-parse -q --verify` exiting 1, `git ls-remote --exit-code` exiting 2 for `<branch>`) is not a failed read, unless the check above says so; `origin/<default>` not resolving is. The branch is the change's first-layer branch, `<feat-name>` with its type prefix's hyphen as a slash (`feat-example` → `feat/example`; Layer branches in `dev`'s `SKILL.md`).

**Otherwise `/dev spec`** uses the worktree `git worktree list --porcelain` shows for that branch (an entry marked `prunable`, whose directory is gone, is reported and stops the run, writing nothing beyond the fetch: pruning or recreating it is the user's call); else, if the branch exists locally or only on the remote (`git rev-parse -q --verify refs/heads/<branch>`, then an `origin/<branch>` that counts above), creates its worktree with `GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null wt switch <branch> --no-cd --no-hooks`, which for a remote-only branch also creates the local branch tracking it (`--create` there would fork a new one); else creates both with `GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null wt switch --create <branch> --base origin/<default> --no-cd --no-hooks` (the base just checked, since without `--base` it starts from the local default branch, which can differ; with a stale `origin/<branch>` it still starts there and tracks nothing, and worktrunk's hint to run without `--create` is not followed; `--no-hooks` skips worktrunk's project hooks and the `GIT_CONFIG_*` variables set `core.hooksPath=/dev/null` for every git command `wt` runs, without writing any config, so git's own `post-checkout` hook doesn't run when `git worktree add` checks the worktree out; neither kind of hook fits `/dev spec`'s artifact-only scope; a later `/dev <feat-name>` works in that worktree as usual). It finds that worktree's path, existing or just made, in `git worktree list --porcelain` (the `worktree` line of the branch's entry), not in `wt list`. Then, before Steps 1–5 write, it resolves the change folder, `proposal.md`, each `specs/<capability>/spec.md` (or `specs/stories.md` for a legacy folder), `design.md` and `tasks.md` (`realpath -m`): if any resolves to anything but its own path under `openspec/changes/<feat-name>/` in that worktree (its root resolved the same way), as through a symlink, it reports that destination and where it resolves and stops, writing nothing further. Otherwise it runs Steps 1–5 below there. It writes only `proposal.md`, the `specs/<capability>/spec.md` deltas, `design.md` and `tasks.md`: no `scope-brief.md` (a later `/dev <feat-name>` reconstructs the brief through pickup, and the user approves this `design.md` then, whatever Path the brief gets, before it is saved and before Phase 1, as `lifecycle.md` says), `issues.md` or `sprint-contract.md`. A `design.md` that `/dev spec` writes comes from `arch-review.md`, read in this same run: with no brief, the change counts as not `bounded`. An existing valid one is preserved (Step 4) and, like every `/dev spec` design, shown and approved on pickup before Phase 1.

**`/dev spec` stops at Step 5's report** and leaves the folder uncommitted in the worktree for a later `/dev <feat-name>` to pick up: it never commits, pushes, files an issue, opens a PR, writes to a tracker or enters a lifecycle phase.

## Step 1: Detect setup or archive state

Before creating, check `openspec/changes/<feat-name>/` in the project repo:

| Existing state | Action |
|---|---|
| Folder does not exist | Create the setup artifacts in Steps 2–4; leave later-owned artifacts absent |
| Folder exists, artifacts complete | Output folder path, skip creation |
| Archive instruction received | Run the Archive action: merge the deltas into `openspec/specs/`, then move the folder to `openspec/changes/archive/<feat-name>/` — do not check issue state (the move ships in the change's PR, so merging archives it) |

For an archive instruction from `dev`, use Archive action below instead of setup. For a complete existing folder, report its path and stop. For a partial folder, identify what is missing and preserve valid existing artifacts while completing the requested setup.

## Step 2: Resolve scope and artifact sources

**Change folder location:** `openspec/changes/<change-name>/` inside the project repo. The change name is kebab-cased with the change type as prefix: `feat-` for a story group ("Onboarding" → `feat-onboarding`), `fix-` for a bug, `chore-` for non-feature work. Specs live in a `specs/` subdirectory within the change folder, one `specs/<capability>/spec.md` per capability the change touches (kebab-case, `[a-z0-9-]+`; an existing capability in `openspec/specs/` keeps its name).

**Bug fixes and other changes with no story group:** use `**Story group:** none (<source of the requested change>)` in `proposal.md`. Derive the spec requirements and scenarios from the requested observable outcome and acceptance criteria; no discovery artifact or invented story group is required. For a bug, include the broken behaviour from the user’s side as a scenario, plus a regression-guard scenario if the fix adds one. Everything else is unchanged.

**Artifacts and their sources:**

| File | Source | Rule |
|---|---|---|
| `proposal.md` | `one-pager.md` or `lean-canvas.md` + story group | Derived — no questions needed; the story group's job stories, when a discovery artifact supplies them, go verbatim into its Rationale |
| `specs/<capability>/spec.md` | The story group's outcomes, or the requested change | OpenSpec delta: requirements (RFC 2119 wording) each with WHEN/THEN scenarios, every scenario carrying a `<capability>/<slug>` ID. Job stories are not requirements; derive requirements from their outcomes |
| `design.md` | `arch-review.md` output; for a `bounded` change, a short design note | Written verbatim from the output of `arch-review.md`, read inline in the same run — do not reformat or summarize; then add the RFC-style headings below where they apply (`## Motivation`, `## Alternatives` only for options `arch-review.md` didn't compare, `## Drawbacks`, `## Open questions`). A `bounded` change (the Path in the Scope Brief) skips `arch-review.md`: write the options as a short trade-off table, the choice, and what it sacrifices, and keep that note short: add a heading only where it has content |
| `tasks.md` | Derived from `design.md` + story scope | One section per layer, named and ordered as the project defines them (see Layers); omit empty layers |
| `sprint-contract.md` | Derived from `specs/` | Written by `dev` from the evaluator's report at Phase 3 — do not create during Phase 0 |
| `issues.md` | Written by tracker integration (`linear` or `github`) | Do not create — leave absent at this stage |

**Layers** come from the project, never from this reference: the layer names and their order in the repository's `AGENTS.md`, or the rules in `openspec/config.yaml` if it has them. If the project names no layers, ask the user once and suggest they add them to `AGENTS.md`.

## Step 3: Write proposal and specs

1. If the request or discovery artifacts name a story group, resolve it and confirm only when ambiguous. Otherwise use the no-story-group path above for a bug, chore or other requested change.
2. If `proposal.md` or the spec deltas are missing or invalid, write them using the source rules above and templates below, preserving a valid existing one. For a change without a story group, use the no-story-group rule above. Spec rules: one `specs/<capability>/spec.md` per capability, containing only `## ADDED|MODIFIED|REMOVED|RENAMED Requirements` sections; MODIFIED repeats the whole requirement block, REMOVED names the requirement with `**Reason**` and `**Migration**` lines, RENAMED lists `- FROM:` and `- TO:` headings in pairs (a FROM without its TO, or a TO without its FROM, is refused by the script) and never changes a scenario ID (a requirement both renamed and changed: a later change modifies it under its new name; the same delta can't both rename and modify it, and the script refuses MODIFIED of the new name in the same delta; or use a REMOVED + ADDED); every requirement has at least one scenario; every scenario heading carries its ID as `#### Scenario: [<capability>/<slug>] <title>`, the ID being kebab-case, fixed at creation and never reused for another scenario (not even a removed one's). Where the project's `openspec/specs/` holds a capability, read it first so ADDED does not duplicate a requirement and MODIFIED copies the current block. An existing valid `specs/stories.md` folder (written before this format) is preserved and not converted; it is accepted as is, and the coverage script is skipped for it.
3. Carry the Scope Brief’s exclusions into non-goals and its Also update items into the planned scope. Leave plan checkboxes unticked.

## Step 4: Produce the design and layer tasks

1. Preserve an existing design that still satisfies the scope and specs. If `design.md` is missing or invalid, produce it: write the short design note for a bounded change, or, for other changes, read `arch-review.md` and preserve its output verbatim.
2. Derive missing or invalid tasks from the preserved or newly produced design and the specs. Use only the project’s layer names and order, omitting empty layers.
3. If `tasks.md` is missing or invalid, write it, preserving a valid existing one. Do not create `issues.md` or `sprint-contract.md`; their later owners remain unchanged.

## Step 5: Verify the artifacts and hand off

Check that each ADDED and MODIFIED requirement has at least one scenario (REMOVED entries carry only the name, `**Reason**` and `**Migration**`, and RENAMED only `FROM`/`TO`, so neither needs one), every scenario ID is `<capability>/<slug>` and unique within its capability, tasks stay within the scope and cover the applicable layers, and every file follows its source rule. When `openspec` is on `PATH`, run `openspec validate <feat-name> --type change --strict --no-interactive` from the repository root, never `--all`, which also fails on any other active legacy folder (the heading form with the `[<capability>/<slug>]` prefix was checked against it and is accepted; a `--strict` spec also needs a `## Purpose` of at least 50 characters, which matters for the living spec, not deltas); otherwise say in the report that validation was skipped because the CLI is absent. A legacy `specs/stories.md` folder: each story's outcome has acceptance criteria, and the script and validator don't apply. Report the change folder path, created/reused files and any missing input, then return to the caller. Do not start implementation or mark work evaluated.

`dev`'s Phase 0 lives in `playbook-change.md`, beside this reference; Phases 1–6 (including evaluation and the archive move) live in its `lifecycle.md`. Phase references below use those owners.

## Archive action: Merge, then move, only when dev instructs it

Receives an explicit archive instruction from `dev` (never self-triggers). In **one commit**, as the last commit before `dev`'s completion phase:

1. If `specs/` holds capability deltas, first require a clean living-spec tree: `git status --porcelain --ignored --untracked-files=all -- openspec/specs` must print nothing (ignored files included); otherwise stop, naming the paths, and touch nothing (the owner commits or removes unrelated living-spec edits first), so the staging and restore below touch only what the merge wrote. Then run `python3 -I <dev>/scripts/spec-coverage.py merge --living openspec/specs --change openspec/changes/<feat-name>` from the repository root (`<dev>` is `dev`'s own directory, where `scripts/eval-export.sh` lives). It applies every delta to `openspec/specs/<capability>/spec.md`, creating an absent one and deleting a capability whose last requirement a delta removed (it prints `removed: <capability>`). On refusal (a MODIFIED, REMOVED or RENAMED requirement the living spec lacks, a duplicate requirement name or scenario ID, an ID whose prefix isn't its capability, a requirement targeted more than once in one delta by MODIFIED, REMOVED or RENAMED, a RENAMED, MODIFIED or REMOVED target missing from the living spec as it was before the delta, a rename that collides with an existing, ADDED or otherwise targeted name, a symlink in the living spec tree or a delta's `spec.md`, or symlinked path components in the living spec or change folder) it exits 1, names each offender and writes nothing: stop, report the output, and do not move the folder. A destination `spec.md` with more than one hard link is refused the same way. After a successful merge, stage its output with `git add -- openspec/specs`, so a restore after a failed `openspec validate` (`git restore --source=HEAD --staged --worktree -- openspec/specs`) also removes capability files the merge created. Then run `git status --porcelain --ignored --untracked-files=all -- openspec/specs`: `--untracked-files=all` keeps a `status.showUntrackedFiles` setting from hiding files, here and in the clean-tree check. With staged entries only, go on. Any `!!` or `??` line is a file the commit would miss (likely an ignore rule), so stop: run `git restore --source=HEAD --staged --worktree -- openspec/specs` (on a first archive with nothing staged it fails with `did not match any file(s) known to git`: nothing to restore, go on), remove the paths on the `!!` and `??` lines (the restore leaves them, and the clean-tree requirement above means `merge` created them), do not move the folder, and name the paths and the likely cause. A legacy folder with only `specs/stories.md` has no deltas: skip the merge, staging, validation and restore, and say so.
2. Only when `merge` ran (the change has capability deltas) and `openspec` is on `PATH`, run `openspec validate --specs --strict --no-interactive`, which checks the living spec the merge wrote; not `--all`, which rejects every active legacy folder ("Change must have at least one delta"), this one included. A failure is reported and stops the archive, after `git restore --source=HEAD --staged --worktree -- openspec/specs` undoes what the merge wrote, so nothing half-archived is left. When it isn't, the run says validation was skipped.
3. Always: `mkdir -p openspec/changes/archive` (a project's first archive has no archive folder yet), then `git mv openspec/changes/<feat-name> openspec/changes/archive/<feat-name>`, then commit the merged `openspec/specs/` files and the move together. The path stays `openspec/changes/archive/<feat-name>/` (never the CLI's dated folder), so pickup and Phase 6 still find the change.

Does not verify issue state: the issues close when that PR merges. Later edits (a re-evaluation) go to the archived folder in place; it never moves back and the merge never runs twice.

## Artifact templates

**`proposal.md` template:**
```markdown
# Proposal: <Feature Name>
**Change:** <feat-name>
**Story group:** <Onboarding | Core Loop | Edge Cases>
**Date:** YYYY-MM-DD

## Scope
[1-3 sentences: what this change builds]

## Rationale
[1-3 sentences: why now, then the story group's job stories verbatim when a discovery artifact supplies them]

## Out of scope
[Explicit exclusions — YAGNI]
```

**`specs/<capability>/spec.md` template** (a change delta; the living spec at `openspec/specs/<capability>/spec.md` has the same shape with `# <capability> Specification`, a `## Purpose` of at least 50 characters and `## Requirements` instead of delta sections, and `merge` creates it when absent):
```markdown
## Purpose
[Only for a new capability: one sentence of at least 50 characters on what it is for. Omit it for an existing capability; `merge` generates a placeholder sentence when a new one has none.]

## ADDED Requirements

### Requirement: <Name>
The system SHALL <observable behaviour>.

#### Scenario: [<capability>/<slug>] <Title>
- **WHEN** <situation>
- **THEN** <observable outcome>

## MODIFIED Requirements

### Requirement: <Existing name>
[the whole requirement block as it should read now, scenarios included]

## REMOVED Requirements

### Requirement: <Existing name>
**Reason**: <why>
**Migration**: <what replaces it, or none>

## RENAMED Requirements
- FROM: `### Requirement: <Old name>`
- TO: `### Requirement: <New name>`
```

Keep only the sections the change uses. A scenario is one verifiable behaviour; its THEN is what a test must assert. Heading format check: `openspec validate --strict` accepts the `[<capability>/<slug>]` prefix in the heading (verified on openspec 1.5.0); a project whose validator rejects it can put an `ID: <capability>/<slug>` line directly under a plain `#### Scenario: <Title>` heading instead, and the script reads either form.

**Legacy `specs/stories.md`** (accepted, never written for a new change): `## Story N` sections with `When … I want to … so I can …` and a `### Acceptance criteria` checkbox list. Leave an existing one as it is.

**`tasks.md` template:**
```markdown
# Tasks: <Feature Name>
**Change:** <feat-name>
**Date:** YYYY-MM-DD

## :<first-layer>
- [ ] [task]

## :<next-layer>
- [ ] [task]
```

One section per project layer, in the project's order. Omit layer sections that have no tasks for this story group. In a change with more than one layer, each layer section begins with a `Scenarios:` line listing the scenario IDs that layer delivers, and every scenario of the change is in exactly one layer; a single-layer change omits the line.

**`sprint-contract.md` template:**
```markdown
# Sprint Contract: <Feature Name>
**Change:** <feat-name>
**Date:** YYYY-MM-DD
**Derived from:** specs/

## :<layer-name>
- [ ] [concrete testable assertion derived from acceptance criteria]
- [ ] [concrete testable assertion]
```

Never write a `Cross-review:` or `Evaluated at:` line into the contract: `dev` adds them from a real review outcome (Phase 4) and a real evaluator run (Phase 3). A line's presence says the step was recorded; its value says the outcome (`converged at`, `unavailable:` or `skipped`), and only `converged at` is review coverage.

Layer names are taken from `tasks.md` headings. One section per layer present in `tasks.md`.

## Constraints

- When invoked with a Scope Brief (from `dev`), keep `proposal.md` and `tasks.md` inside it: its **Explicitly out of scope** items go in the proposal as non-goals, and its **Also update** items become tasks
- `design.md` is written verbatim from `arch-review.md` output — never reformatted or summarized; the RFC-style headings are appended after it, not woven in (a `bounded` change's short design note is the exception)
- Checkboxes in `tasks.md` (and a legacy `specs/stories.md`) stay unticked: they are the plan, and `sprint-contract.md` is the record of what was verified. Reviewers shouldn't flag unticked boxes
- The archive move happens in the change's own PR, as its last commit (see `dev` Phase 4), so merging archives it
- `issues.md` is written by tracker integration (`linear` or `github`), not `spec-writer.md` — do not create it here
- Archive action is only invoked by `dev` — never self-triggered; it stops without moving anything when `merge` refuses
- A scenario ID is never reused, and `merge` can't see a removed one: don't give a new scenario a removed scenario's ID
- Change name is kebab-cased with a type prefix: `feat-` (story groups), `fix-` (bugs), `chore-` (non-feature work)
- Omit empty layer sections from `tasks.md`
- `sprint-contract.md` is written by `dev` at Phase 3, from the evaluator's report — never created by `spec-writer.md` during Phase 0; leave absent at setup time

## Examples

**Creating a change folder:**

Story group: Onboarding (Habit Tracker)

Change folder created at `openspec/changes/feat-onboarding/`:

```
proposal.md       ← scope: first-time user adds a habit without friction
specs/
  habits/
    spec.md       ← ADDED requirements, each with scenarios such as `[habits/add-blank-name]`
design.md         ← arch-review.md output (verbatim): HabitRepository in the first layer, HabitListScreen in the second, then Motivation, Drawbacks and Open questions headings
tasks.md          ← one section per project layer that has work (here two: :<layer-1>, :<layer-2>)
issues.md         ← absent at creation time; written later by tracker integration (linear or github)
sprint-contract.md  ← absent at creation time; written at Phase 3 from the evaluator's report
```

`specs/habits/spec.md` for this example (a delta):
```markdown
## ADDED Requirements

### Requirement: Habit names
The system SHALL reject a blank habit name.

#### Scenario: [habits/add-blank-name] Blank name rejected
- **WHEN** the user submits the add-habit form with a blank name
- **THEN** no habit is created and the form shows a name error
```

`tasks.md` for this example:
```markdown
# Tasks: Onboarding
**Change:** feat-onboarding
**Date:** 2026-03-23

## :<layer-1>
- [ ] Define Habit schema in SqlDelight
- [ ] Implement HabitRepository with insert and getAll operations
- [ ] Write unit tests for HabitRepository

## :<layer-2>
- [ ] Implement HabitListScreen composable with empty state
- [ ] Implement AddHabitScreen composable with a name field
- [ ] Wire navigation between HabitListScreen and AddHabitScreen
```
