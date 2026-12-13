# OpenSpec change → Linear issues

The workflow `dev` runs in Phase 1 of its `../dev/references/lifecycle.md` when Linear is the tracker. Read the main `SKILL.md` first for access and rules.


## When to use

**Invoke for:**
- Translating an OpenSpec change into Linear issues — "create issues for feat-X", "open issues for feat-X"

**Entry detection:**
- `issues.md` exists in the change folder → issues already created; output existing identifiers and stop
- No `issues.md` → first run; create parent issue + sub-issues and write `issues.md`

## Principles

**Input:** OpenSpec change folder path (e.g., `openspec/changes/feat-onboarding/`). Reads `proposal.md` (parent issue title; its Rationale holds the job stories), the spec requirements and scenarios in `specs/<capability>/spec.md` (the scenario IDs and WHEN/THEN text), or a legacy folder's `specs/stories.md` (stories and acceptance criteria), which is accepted as is, and `tasks.md` (layer list).

**Output:** One parent issue + one sub-issue per layer present in `tasks.md`. Only layers with tasks are created — no empty placeholder tickets.

**Single layer:** when `tasks.md` has only one layer, create **one** issue, no parent: the layer label plus the type label, the stories or scenarios in its body, and `issues.md` holds just that layer's line. A parent with a single child is bookkeeping with no information in it.

**Tools:** the Linear MCP `save_issue` for issues, `list_issue_labels` and `save_issue_label` for labels.

**Conversation flow:**
1. Check for `issues.md` in the change folder — if present, output existing identifiers and stop
2. Read `proposal.md`, the specs (`specs/<capability>/spec.md`, or a legacy `specs/stories.md`), and `tasks.md`
3. Resolve any team/project explicitly requested by the caller first, otherwise use the project's `AGENTS.md`. If still ambiguous, ask the user once. Record the answer in `AGENTS.md` only when that local edit is authorized; without that authority, use the confirmed identifiers for this operation without editing instructions.
4. Check existing labels with `list_issue_labels` for the team; create missing ones with `save_issue_label` (team-scoped, `teamId` = the team UUID)
5. Create parent issue, then sub-issues referencing it via `parentId`
6. Write `issues.md` anchor file immediately
7. Output: parent identifier + sub-issue identifiers per layer

**Parent issue fields:**
- `title`: feature name from `proposal.md`
- `description`: the job stories from `proposal.md`'s Rationale, or from a legacy `specs/stories.md`; when neither has any, the requirement names from the specs
- `team`: confirmed team name
- `project`: confirmed project name
- `labels`: type label (`feat` / `fix` / `chore`)
- `state`: `"Backlog"`

**Sub-issue body format:**
```
Part of: <parent-identifier>

## Stories this addresses
- When [situation], I want to [motivation], so I can [outcome]

## Acceptance criteria
- [ ] [one per scenario relevant to this layer: `<capability>/<slug>` and its THEN; from a legacy `specs/stories.md`, its acceptance criteria]
```

**Sub-issue fields:**
- `title`: `<feature name>: <layer> layer` (e.g., `Onboarding: <layer-1> layer`)
- `team`: same as parent
- `project`: same as parent
- `parentId`: parent issue identifier (e.g., `APP-12`)
- `labels`: `layer:<layer>` (the `tasks.md` heading without its colon) + type label
- `state`: `"Backlog"`

**`issues.md` anchor format:**
```
parent: <identifier>
<layer>: <identifier>   # one line per layer
```
Include only layers that have sub-issues. Written immediately after all issues are created.

**Label creation:** check with `list_issue_labels` first, create missing ones with `save_issue_label`. Do not override labels that already exist.

| Label | Purpose | Suggested color |
|---|---|---|
| `layer:<layer>` | One per layer in `tasks.md` | `#e4e669`, `#a2eeef`, `#d4c5f9`, … |
| `feat` | New feature | `#0075ca` |
| `fix` | Bug fix | `#d73a4a` |
| `chore` | Non-feature work | `#cfd3d7` |

## Constraints

- Idempotent: always check for `issues.md` before creating anything
- Only create sub-issues for layers that have tasks in `tasks.md`
- Write `issues.md` immediately after issue creation — do not wait
- `issues.md` fields use the `tasks.md` layer names in lowercase, without the colon (`:<layer>` → `<layer>`)
- Sub-issues must reference the parent via `parentId` — do not use `relatedTo`
- Do not create labels that already exist

## Examples

**Habit Tracker — Onboarding (team: App, project: Habit Tracker):**

Parent created: `APP-12 — Onboarding` (labeled `feat`)

Sub-issues:
- `APP-13 — Onboarding: <layer-1> layer` (labeled `layer:<layer-1>`, `feat`) — parentId: `APP-12`
- `APP-14 — Onboarding: <layer-2> layer` (labeled `layer:<layer-2>`, `feat`) — parentId: `APP-12`

`issues.md` written to `openspec/changes/feat-onboarding/`:
```
parent: APP-12
<layer-1>: APP-13
<layer-2>: APP-14
```

No field for the project's other layers: this story group had no tasks there.
