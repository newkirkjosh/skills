# Design: one entry point for development work (#58)

## Decision
Which catalog skills become `dev` playbooks or internal references, so that `/dev` is the only command for development work, as in pstack's `poteto-mode`, without breaking the two ways a skill is selected today: the user naming it, and a user-owned repository's `AGENTS.md` naming a single-task skill.

Fixed by the owner: "I would want everything to just be routed through some playbooks." Already in place (#55): `dev` routes to `status`, `investigation`, `prototype`, `pickup`, `bug-fix`, `change`, `setup`, with `lifecycle.md` shared by the last two.

## Current responsibilities (verified by reading each SKILL.md and grepping references)

| Skill | Lines | Bundled files | Who starts it today |
|---|---|---|---|
| `team` | 121 | 3 references, fx license | the user (`/team`) |
| `learn` | 157 | `inbox.md`, fx license | the user (`/learn`, `/learn note`, `/learn review`); the global CLAUDE.md writes inbox records in its format and suggests `/learn review` |
| `discovery` | 362 | none | the user |
| `cross-review` | 72 | 4 references (`review-continuity`, `codex`, `claude`, `coderabbit`), `cross-review.sh` + test | `dev`, `team`, `learn`, `discovery` (document review and its ledger for viability); the user for a draft review; Codex sessions (`cross-review claude`) |
| `arch-review` | 72 | none | `spec-writer` and `playbook-change` for an architectural change; the user for a structure question |
| `spec-writer` | 185 | none | `dev`; the user, for artifacts only (it stops at the verified change-folder path) |
| `github` | 82 | 6 references, 4 scripts + tests, fx license | `dev`, `team`, `learn`, `cross-review`; the user for issue and PR mechanics |
| `linear` | 66 | 1 reference | `dev`; the user; a repository `AGENTS.md` line ("before creating, changing or closing a tracker issue", the example in this catalog's own `AGENTS.md`) |
| `verify-change` | 112 | assets, scripts, fx license | `dev`'s evaluator; a repository `AGENTS.md` line |

Observed problem: five workflows a user starts by name (`team`, `learn`, `discovery`, `cross-review`, `arch-review`) sit beside `/dev` in the skill list, so development work has six front doors.

Constraint found while tracing: a repository's `AGENTS.md` may select only a **single-task** skill, never a workflow (`AGENTS.md` Explicit invocation; `REVIEW.md:22`). `linear` and `verify-change` are selected that way, and `github` is the GitHub counterpart of `linear`. Folding them into `dev` would leave those lines naming nothing.

## Options

| | A: fold workflows and dev-only helpers; keep single-task skills | B: fold everything, including `github`, `linear`, `verify-change` | C: keep the skills, add thin `dev` playbooks that call them |
|---|---|---|---|
| Skill list | `dev` plus 3 single-task skills (and the non-dev skills) | `dev` only | unchanged: every skill still listed |
| `AGENTS.md` selection | unchanged | broken: a line can't name a workflow | unchanged |
| Owner's goal | met for every workflow | met | not met: the list is the complaint |
| Move cost | large, mechanical | larger, plus a new selection mechanism | small |
| Maintainability | one owner per rule | one owner per rule | each rule reachable two ways |

## Recommendation: A

### What moves where
- `team` → `references/playbook-team.md`, with `team-merge-gate.md`, `team-preflight.md`, `team-run-state.md`. Run state stays at `<common git dir>/team/` so in-flight runs survive the move.
- `learn` → `references/playbook-learn.md` (default, note and review modes) and `references/learn-inbox.md`.
- `discovery` → `references/playbook-discovery.md`; its output feeds `change` as today.
- `cross-review` → `references/playbook-review.md` for a review the user asks for directly, `references/cross-review.md` for the rules the lifecycle, `team`, `learn` and `discovery` call, all four of its references as `references/cross-review-review-continuity.md`, `-codex.md`, `-claude.md`, `-coderabbit.md`, and `scripts/cross-review.sh` + `scripts/test-cross-review.sh`. Discovery's document-mode call is repointed in the same change.
- `arch-review` → `references/arch-review.md`, loaded by `change` for an architectural change and by `investigation` for a structure question. The write-free route in `SKILL.md` names that case explicitly ("how should I structure X", "where should Y live", "recommend a boundary for Z" → `investigation`), and `investigation` returns the recommendation and stops, writing nothing.
- `spec-writer` → `references/spec-writer.md`, loaded by `change` and `bug-fix`, and reached directly by `/dev spec <feat-name>`, which keeps today's artifact-only operation: it writes the change folder in a worktree and stops at the verified path, starting no lifecycle. For a change that isn't `bounded` it loads `arch-review.md` for `design.md`, as `spec-writer` does today, inside the same artifact-only run.
- `github`, `linear`, `verify-change` stay skills, and `dev` keeps calling them by name.
- Non-development skills (`product-research`, `unifi`, `session-log`, `session-prep`, `srd-import`) are untouched.

References stay one level deep and flat (`AGENTS.md` Layout), so a moved file takes its old skill's name as a prefix wherever two names would collide.

### Routing additions (in `SKILL.md`)
Every new playbook is reached only by its name: `/dev team …`, `/dev learn …` (`note`, `review`), `/dev discovery …`, `/dev review …`, `/dev spec …`. Wording never selects one, because each writes outside one change (`team` merges, `learn` edits the catalog or the private inbox, `discovery` writes product artifacts, `review` writes a ledger). A named playbook is checked after the interrupted-sync check and before every other route, so `/dev team` with an in-progress change in the list still starts `team`, not `pickup`. A `team` re-invocation of a coordinator still goes to `pickup`, as today.

### Rules that change
- **Merging:** "`dev` never merges" becomes "only the `team` playbook merges, after re-checking every gate". The standalone "merge it" rule after a handoff is unchanged.
- **Handoffs and write authority move unchanged:** `bug-fix` and `change` stop at merge-ready; `learn` at its diff and report, with commit, push and PR needing separate authority; `discovery` at its artifacts or an unresolved decision; `review` at its findings, the caller owning any service write; `spec` at the verified artifact path. Each playbook file states its own terminal report and write scope first, as the #55 playbooks do.
- **Invocation boundary:** "the user names `dev`, or `team` runs it for one change" becomes "the user names `dev`, or the `team` playbook runs it for one change". A `team` coordinator is still started with "Use the dev skill for <feat-name>", which stays valid.
- **Licenses and provenance:** `dev`'s `LICENSE.txt` already carries the fx/skills MIT notice; the `license:` line lists every adapted part. `metadata.upstream` stays the one field the rules require (`AGENTS.md:52`, `REVIEW.md:40`) and becomes a space-separated list of commit-pinned URLs, one per adapted part (today's `dev`, `team` and `learn` pins), so each can still be diffed. `github` and `verify-change` keep their own.

### Outside this repository (owner's files)
The global CLAUDE.md's Skill Learnings section (its chezmoi source, line 19) tells agents to write records in the format of the `learn` skill's `references/inbox.md` and to suggest `/learn review`. After the `learn` add PR merges and the main checkout is updated (`git pull --ff-only`), both targets are verified locally (the installed `dev` resolves to a checkout containing `references/playbook-learn.md` and `references/learn-inbox.md`). Only then does a dotfiles PR point Skill Learnings at `dev`'s `references/learn-inbox.md` and `/dev learn review`; the owner merges it, runs `chezmoi apply ~/.claude/CLAUDE.md`, and it is verified by reading the applied file. Both inbox references work until retirement, which waits for this step. Nothing in this repository edits the dotfiles.

### In-flight runs: add every playbook first, retire every old skill together
A session that loaded an old skill (a `team` supervisor of any repository, a standalone `cross-review`, a `learn` review) reads its bundled files until it ends, and the installed skills are one shared checkout. No lock covers all of them: `team`'s lock is per supervised repository, and standalone reviews take none. Old skills also call each other (`spec-writer` → `arch-review`, `discovery` → `cross-review`, `team` preflight → `cross-review.sh`), so removing one at a time can break a caller that is still installed.

So the move has two phases:
1. **Overlap.** Each add PR copies a skill into `dev` and repoints every new-side caller; no add PR deletes or edits an old folder. During the overlap:
   - **Both `team` entries are merge-capable.** `dev`'s invocation boundary and the Merge policy name the `team` skill and the `team` playbook alike as able to start and re-invoke `dev` coordinators and to merge after re-checking every gate, so a coordinator started by either qualifies.
   - **One runner at a time until the copy exists, then both.** Before the `cross-review` add PR, `skills/cross-review/scripts/cross-review.sh` is the only runner and stays patchable as today. The add PR copies it with every guard fix merged by then. From that PR to retirement, a fix to the review sandbox or tool limits changes both copies in the same PR, with both regression suites passing (CI runs every `skills/*/scripts/test-*.sh` present), and the Merge policy reserves both paths.
   - **`team` preflight checks the runner `dev` uses.** The `cross-review` add PR also points the new `team` playbook's preflight at `skills/dev/scripts/cross-review.sh`. Since that PR switches `dev`'s lifecycle to the new runner, it also makes the one allowed edit to a frozen folder: the old `team` preflight checks the same new path, so a run started by `/team` fails preflight before launching workers if that runner is broken. Because that PR switches the runner every `dev` coordinator uses, the owner merges it in the same kind of quiet window as retirement: no `team` run, from either entry, is active from the idle check until the main checkout is updated, so no supervisor that preflighted the old runner launches a worker on the new one.
   - **Old folders are otherwise frozen**, so they can't drift from what they were when copied; the guard-fix and preflight edits above are the only exceptions.
2. **Retirement, one PR for every old folder**, after every add PR has merged and the dotfiles change (below) is applied and verified. The owner merges it in one quiet window: no session using a catalog skill runs from the idle check until the main checkout is updated and `scripts/install.sh` has removed the dangling links, and none starts in between. Deleting all of them at once leaves no old caller pointing at a removed dependency.

### Order: five PRs, plus one dotfiles PR (this repository has no layers)
1. `team` (the reported case; touches the Merge policy wording, so the owner merges it).
2. `learn`, then the dotfiles PR; the owner merges both.
3. `discovery`, `spec-writer`, `arch-review`.
4. `cross-review`, last: it moves `skills/cross-review/scripts/cross-review.sh` and its test, which the Merge policy reserves, so the owner merges it and the policy's paths change in the same PR.
5. Retirement of every old folder (In-flight runs, above); the owner merges it.

Each add PR copies the skill into `dev`, repoints every new-side caller (`grep -rn '<old>' skills/dev scripts/ AGENTS.md README.md REVIEW.md .coderabbit.yaml`) and passes `scripts/check-refs.sh`. The retirement PR repoints anything still naming an old skill (`grep -rn` over the whole repository, since `check-refs.sh` does not match every invocation form) and deletes every old folder.

**Sacrificed:** `dev` grows to roughly twenty reference files, and loading `learn` or `team` now goes through `dev`'s router, one more file read per run. The skill list no longer advertises these workflows; `/dev`'s description and router are the only map. B would be preferable only if repositories stopped selecting single-task skills from `AGENTS.md`.

**YAGNI flags (surfaced, not removed):** `playbook-review` duplicates part of `cross-review.md`; it earns a file only because a direct review request needs its own scope and stop rule. Splitting `arch-review` between `change` and `investigation` assumes the standalone structure question is still asked; if it isn't, `arch-review.md` needs only the `change` caller.
