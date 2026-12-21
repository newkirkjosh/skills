# Discovery

**Write scope:** only the discovery artifacts under `<plans-dir>/<project-name>/` (`viability.md`, `one-pager.md` or `lean-canvas.md`, `job-stories.md`, `user-flows.md`; the folder is created if absent), the viability review ledger Phase 0 step 3 names, and the temporary files that step's document review writes in scratch space (its prompt file and log, and its script's temporary directory, which `mktemp -d` creates under `${TMPDIR:-/tmp}`, so that directory is the destination checked). Nothing in the repository or change worktree it runs from: no Scope Brief, change folder, branch, worktree, issue, commit or push, even when run from a change's worktree. If the resolved `<plans-dir>` (`realpath -m`, so a symlink into a checkout is caught) lies under any checkout root of the repository it is run from (any `worktree` path `git worktree list --porcelain` prints there: the main checkout and every linked worktree; and the current checkout's `git rev-parse --show-toplevel`, since inside a submodule that list shows its git directory instead of its checkout; so a submodule or nested repository inside one counts too), or `LC_ALL=C git rev-parse --path-format=absolute --git-common-dir`, run from any existing directory at or above it, prints the same path as from the current directory (which also finds a main checkout that list omits: a submodule's or a `--separate-git-dir` repository's), report that and stop before any write. A directory where that command fails with `not a git repository (or any` is in no repository and matches nothing; any other failure stops too. If the current directory itself is in no repository, there is nothing to guard: skip these checks. Otherwise apply the same check to `<plans-dir>/<project-name>`, each artifact path, the viability review ledger and those temporary files, resolved the same way, before writing it. This session is not a `dev` coordinator. The terminal report is Step 3's: the project directory, artifact paths, viability verdict and review state, MVP scope, story groups and screens, or the specific unresolved decision (a stopped review's blockers and the authorization another round needs included).

## Step 1: Resolve the project and entry phase

**Explicit use only** — the user runs `/dev discovery …` (a named route of `dev`), or `dev` matches a request for product discovery by task and the user confirms it. Repository instruction files cannot start this workflow. Its handoff is the discovery artifacts and their state, or the specific unresolved decision; it does not start implementation. Its rules end at that report.

**Plans directory** — `<plans-dir>` is the plans directory the global CLAUDE.md names, else `~/Developer/docs/plans`.

**Entry point detection** — check `<plans-dir>/<project-name>/` for existing artifacts before starting:

| Existing artifacts | Entry point |
|---|---|
| None | Phase 0: Viability |
| `viability.md` exists, review not complete | Phase 0, step 3: resume the review |
| `viability.md` exists, review complete, no `one-pager.md` or `lean-canvas.md` | Phase 1: One-Pager |
| `viability.md` (review complete) + (`one-pager.md` OR `lean-canvas.md`) exist, and `job-stories.md` does not | Phase 2: Job Stories |
| `viability.md` (review complete) + (`one-pager.md` OR `lean-canvas.md`) + `job-stories.md` exist, user flows do not | Phase 3: User Flows |
| All four artifacts exist, review complete | Summarize current state, ask what to revisit |

The rows are exclusive: an incomplete review (including after `viability.md` changed) always matches the review row, whatever else exists.

**"Summarize current state" format:** One-line verdict from `viability.md`, MVP scope from one-pager/lean-canvas, story count by group (Onboarding / Core Loop / Edge Cases), flat list of screens from the inventory.

If the project folder does not exist, create it at `<plans-dir>/<project-name>/` before Phase 0 begins. Project name is derived from the idea name, kebab-cased (e.g., "Habit Tracker" → `habit-tracker/`).

**Not this playbook:**
- Implementing a feature (use `/dev <feat-name>`)
- Reviewing architecture of an existing project (ask `/dev` the structure question: investigation, or a change's design, reads `arch-review.md`)
- Mid-project scope change (start at the relevant phase directly)

## Step 2: Run the selected phase

### Phase 0: Viability

**Purpose:** "Is this worth building?" gate. Produces `viability.md`.

**Research (runs in parallel before conversation):**
Claude researches three areas simultaneously before asking any questions:
- **Technical feasibility** — known limitations of KMP/Go stack for this use case, existing libraries/solutions, build complexity signals
- **Competitive landscape** — does this already exist, what do existing solutions do well/poorly, what gap remains
- **User/market signal** — evidence of real demand (community discussions, app store reviews, existing workarounds)

Research findings are presented as 2-3 bullets per area — no essays.

**Three cost lenses (evaluated in order):**
1. **Development cost** — estimated build complexity, known technical blockers, stack fit, rough time-to-MVP
2. **Operating cost** — hosting, third-party services/APIs needed, estimated monthly cost at small scale (<500 users) and meaningful scale (~10k users)
3. **Opportunity cost** — what else could this time go toward, is there a simpler version capturing 80% of the value

**Conversation flow:**
1. Present research findings
2. Ask one question at a time to fill gaps Claude couldn't research
3. Draft `viability.md` with a provisional verdict, then send it to `cross-review.md` in document mode (the other model family, read-only), asking it to challenge the go/no-go: the assumption most likely to change the verdict and the evidence for it. Revise the draft and review the new digest until it converges. The `## Cross-Model Review` section holds only the template's fixed pointer from the first review on, so the converged digest names the final file and nothing is edited after it. Record the review itself (reviewer, passes, what it challenged, how the verdict changed, the converged `sha256:` digest) in the document's review ledger (`cross-review-review-continuity.md`) and in your summary to the user, never in `viability.md`. If the reviewer is unavailable, replace the pointer with `Unavailable: <reason>` (no digest covers the draft then) and say so to the user; don't substitute a self-review. If `cross-review.md` stops at its pass limit with blockers, record them in the ledger, keep the verdict provisional, give the user the blockers, and stop: the review is not complete. Resuming after that stop, ask the user to authorize a new round (record it in the ledger; `cross-review.md` then allows it) or to keep the verdict provisional, which leaves the review incomplete.
4. State verdict: **Go** / **Go with constraints** / **No-go**

The review is **complete** only when the section reads `Unavailable: <reason>` and the ledger has no open blocker from an earlier pass (an unavailable reviewer doesn't clear a known blocker: keep the verdict provisional and report both to the user), or the ledger holds a converged record whose `sha256:` digest matches `viability.md` as it is now and no later pass left an open blocker. The pointer alone proves nothing, since the draft carries it before any review runs; the entry table checks completeness, not the file's existence.

**`viability.md` template:**
```markdown
# Viability: <Project Name>
**Verdict:** Go | Go with constraints | No-go
**Date:** YYYY-MM-DD

## Development Cost
[1-3 sentences: complexity estimate, blockers, time-to-MVP]

## Operating Cost
[1-3 sentences: services needed, cost estimates at small and meaningful scale]

## Opportunity Cost
[1-3 sentences: trade-offs, simpler alternatives considered]

## Research Findings
### Technical Feasibility
- [bullet]
### Competitive Landscape
- [bullet]
### User/Market Signal
- [bullet]

## Constraints
[Only present if verdict is "Go with constraints" — specific scope limits. Omit this section header entirely for "Go" or "No-go" verdicts.]

## Cross-Model Review
Reviewed by the other model family with `cross-review.md` in document mode. The review record and the reviewed digest are in this document's review ledger, not here, so the digest covers this file as written.
```

---

### Phase 1: Lean One-Pager

**Purpose:** Structure the committed idea. Produces `one-pager.md` or `lean-canvas.md`.

**Format detection:**
Claude determines project type from the viability conversation or by asking one question:
- **Commercial potential** (intended for external users, possible monetization, market gap identified) → Lean Canvas format → `lean-canvas.md`
- **Personal/passion project** (self-use, hobby, learning, small collaboration) → Lighter format → `one-pager.md`

**Conversation flow:**
1. Use the viability findings to draft the detected format, keeping each field to 1–3 sentences.
2. Present the MVP scope and constraints. If fields remain unresolved, ask 2–3 focused questions together, using the viability context for answers already established.
3. Write the selected file once its scope is established; do not create both formats for the same decision.

**Lean Canvas template (`lean-canvas.md`):**

Note: Markdown table limitations prevent the canonical Lean Canvas spatial layout. Labeled sections preserve all nine blocks without implying incorrect spatial relationships.

```markdown
# Lean Canvas: <Project Name>
**Date:** YYYY-MM-DD

## Problem
[Top 3 problems the product solves]

## Customer Segments
[Target users — who has these problems]

## Unique Value Proposition
[Single clear statement: why this, why now, why you]

## Solution
[Top 3 features or capabilities that address the problems]

## Channels
[How to reach customers]

## Revenue Streams
[How money comes in]

## Cost Structure
[Fixed + variable costs]

## Key Metrics
[How to measure success]

## Unfair Advantage
[What can't be easily copied or bought]
```

**Lighter format template (`one-pager.md`):**
```markdown
# One-Pager: <Project Name>
**Date:** YYYY-MM-DD

## Problem
[1-3 sentences]

## Target User
[1-3 sentences]

## Core Value Prop
[1-3 sentences]

## MVP Scope
**In:** [what's included in the first version]
**Out:** [what's explicitly excluded — YAGNI]

## Key Constraints
[technical, time, or resource constraints that shape decisions]
```

Each field is 1-3 sentences maximum. Claude asks 2-3 focused questions together to fill the template, then writes the file. (Phase 1 asks multiple questions at once — unlike other phases which ask one at a time — because the template has few fields and viability context already establishes most answers.)

---

### Phase 2: Job Stories

**Purpose:** Define what users need to do and why. Produces `job-stories.md`.

**Default format (job stories):**
`When [situation], I want to [motivation], so I can [outcome]`

Used by default — focuses on context and behavior rather than role, better suited for personal apps with one primary user type.

**Fallback format (traditional user stories):**
`As a [role], I want [goal] so that [reason]`

Used only when the project has distinct user roles with genuinely different permissions or flows. When used, the file explicitly states: "Traditional format used — this project has [X] distinct roles."

**Story grouping:**
- **Onboarding** — first-time user experience
- **Core loop** — the primary repeated action the app is built around
- **Edge cases** — error states, empty states, offline behavior

**Conversation flow:**
1. Derive an initial set of stories from the one-pager without asking — present the draft
2. Ask one question at a time to validate coverage and surface missing scenarios
3. Write the file when no new scenarios emerge

**`job-stories.md` template:**

When using traditional user stories, change the `**Format:**` line to `**Format:** Traditional user stories (As a / I want / So that)` and add "Traditional format used — this project has [X] distinct roles." below it. Story syntax changes to `As a [role], I want [goal] so that [reason]`.

```markdown
# Job Stories: <Project Name>
**Date:** YYYY-MM-DD
**Format:** Job stories (When / I want to / So I can)

## Onboarding
- When [situation], I want to [motivation], so I can [outcome]

## Core Loop
- When [situation], I want to [motivation], so I can [outcome]

## Edge Cases
- When [situation], I want to [motivation], so I can [outcome]
```

---

### Phase 3: User Flows + Screen Inventory

**Purpose:** Map the paths a user takes and identify every screen needed. Produces `user-flows.md`.

**Adaptive format:**
Claude detects flow complexity and selects format per flow:

**Simple linear path** → numbered text steps:
```
Flow: Mark a habit done
1. User opens app → Habit List screen
2. Taps a habit → Habit Detail screen
3. Taps "Done today" → streak updates, returns to Habit List
```

**Branching or multi-entry flow** → Mermaid diagram:
```mermaid
graph TD
  A[Home] --> B{Logged in?}
  B -- Yes --> C[Habit List]
  B -- No --> D[Login Screen]
  D --> C
```

Mermaid is used only when a flow has branching logic, conditional paths, or multiple entry points. Linear flows always use text.

**Screen inventory:**
Appended at the end of `user-flows.md` — a flat list of every screen with a one-line description and the job stories it serves.

**Execution order:**
1. Trace each job story into a user path, including the relevant error and empty states.
2. Choose text or Mermaid per flow using the rules above, then map every named screen into the inventory with the stories it serves.
3. Check for stories without a flow and flow screens missing from the inventory. Resolve the gaps and write `user-flows.md`.

**`user-flows.md` template:**
```markdown
# User Flows: <Project Name>
**Date:** YYYY-MM-DD

## Flows

### <Flow Name>
[Text steps or Mermaid diagram]

### <Flow Name>
[Text steps or Mermaid diagram]

---

## Screen Inventory

| Screen | Description | Serves |
|---|---|---|
| Habit List | Main screen showing all habits and today's status | Core loop stories |
| Habit Detail | One habit with its streak and history | Core loop, edge cases |
```

---

## Step 3: Verify the artifacts and hand off

1. Check the viability review state against its ledger and current digest; a pointer or existing file alone does not prove completion.
2. Check that the one-pager/canvas reflects the viability constraints, stories stay within MVP scope, and the flows and inventory cover those stories. Report missing artifacts and unresolved questions rather than implying they are complete.
3. Return the project directory, artifact paths, viability verdict and review state, MVP scope, story groups and screen list. For a stopped provisional review, report the blockers and authorization needed for another round instead of moving to the next phase.
4. Name the available downstream inputs below, then stop. The user or already-active caller decides whether to invoke the next skill.

### Integration with Existing Pipeline

| Downstream `/dev` route | Input from discovery |
|---|---|
| `/dev` structure question or change design (`arch-review.md`) | Constraints from `viability.md` + MVP scope from one-pager inform structure decisions |
| `/dev <feat-name>` | Story groups from `job-stories.md` → OpenSpec changes → GitHub issues |

**Full pipeline:**
```
discovery
  └── viability.md + one-pager.md + job-stories.md + user-flows.md
        └── dev (per story group)
              └── arch-review.md (how to structure it)
```

## Constraints

- One-pager fields are 1-3 sentences maximum — never exceed this
- Job stories format is default; traditional user stories only for projects with distinct roles and different permission flows
- Mermaid diagrams only for branching/multi-entry flows — linear flows always use numbered text
- Viability (Phase 0) cannot be skipped for new ideas with no existing artifacts
- Format detection for Phase 1 (Lean Canvas vs. one-pager) is determined from viability conversation — ask one question only if unclear

## Gotchas

- Existing discovery files do not prove the current viability draft was reviewed; use the digest and ledger.
- An artifact handoff does not authorize creating a branch, tracker issue or implementation run.

## Examples

### Viability verdict example

Project: Habit Tracker (personal — daily habits with streaks)

```
# Viability: Habit Tracker
**Verdict:** Go with constraints
**Date:** 2026-03-22

## Development Cost
Small scope: a list, a detail screen and a local database. Rough time-to-MVP: 2–3 weekends if kept local-only.

## Operating Cost
No backend for MVP. Cross-device sync adds hosting cost; defer to v2.

## Opportunity Cost
A plain checklist captures most of the value; streaks and reminders are what make it worth building over a notes app.

## Research Findings
### Technical Feasibility
- SQLDelight multiplatform fits a local-first list
- Local notifications need expect/actual per platform
### Competitive Landscape
- Many habit apps exist; the gap must be stated concretely or the verdict is No-go
### User/Market Signal
- Personal use first; no external validation yet

## Constraints
- MVP is local-only: no accounts, no sync
- Reminders deferred until the expect/actual notification wrapper is validated

## Cross-Model Review
Reviewed by the other model family with `cross-review.md` in document mode. The review record and the reviewed digest are in this document's review ledger, not here, so the digest covers this file as written.
```

The review record for this example (in the ledger, and in the summary to the user) would read: the reviewer challenged the crowded market; the verdict held because the first user is the builder, and it gained the local-only constraint.

---

### Job stories group example

Project: Habit Tracker — Onboarding group

```
## Onboarding
- When I open the app for the first time, I want to add a habit quickly, so I can see the core experience without setup friction.
- When I add a habit, I want to enter just a name, so I can start tracking without filling out a long form.
- When I add my first habit, I want to see it in my list immediately, so I can confirm the app is working as expected.
```
