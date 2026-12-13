# OpenSpec change → GitHub issues

The workflow `dev` runs in Phase 1 of its `../dev/references/lifecycle.md` when GitHub is the tracker. Read the main `SKILL.md` first for its rules: docs before commands, bodies through files, and every write read back.

**Entry detection:**
- `issues.md` exists in the change folder → issues already created; output existing numbers and stop
- No `issues.md` → first run; create epic + sub-issues and write `issues.md`

## Principles

This is the catalog’s legacy custom layout, not an OpenSpec CLI compatibility claim. No format migration or implicit spec synchronization is performed.

**Input:** legacy custom change folder path (e.g., `openspec/changes/feat-onboarding/`). Reads from the folder `proposal.md` (epic title; its Rationale holds the job stories), the spec requirements and scenarios in `specs/<capability>/spec.md` (the scenario IDs and WHEN/THEN text), or a legacy folder's `specs/stories.md` (stories and acceptance criteria), which is accepted as is, and `tasks.md` (layer list).

**Output:** One parent epic issue + one sub-issue per layer present in `tasks.md`. Only layers with tasks are created — no empty placeholder tickets.

**Issue creation tool:** `gh issue create --label … --body-file <file>`. Write bodies to a file first so Markdown survives quoting. Create missing labels with `gh label create`.

**Conversation flow:**
1. Check for `issues.md` in the change folder — if present, output existing numbers and stop
2. Read `proposal.md`, the specs (`specs/<capability>/spec.md`, or a legacy `specs/stories.md`), and `tasks.md` from the change folder
3. Infer which layers are needed from `tasks.md`. Confirm with the user only when a task's layer is ambiguous; a `tasks.md` whose headings name the layers needs no confirmation
4. Create parent epic issue, then sub-issues referencing it
5. Write `issues.md` anchor file immediately
6. Output: epic number + sub-issue numbers per layer

**Parent epic issue:**
- Title: feature name from `proposal.md`
- Body: the job stories from `proposal.md`'s Rationale, or from a legacy `specs/stories.md`, as context; when neither has any, the requirement names from the specs
- Labels: `epic` + type label (`feat` / `fix` / `chore`)

**Sub-issue body format:**
```
Part of: #<parent-issue-number>

## Stories this addresses
- When [situation], I want to [motivation], so I can [outcome]

## Acceptance criteria
- [ ] [one per scenario relevant to this layer: `<capability>/<slug>` and its THEN; from a legacy `specs/stories.md`, its acceptance criteria]
```

**Sub-issue labels:** `layer:<layer>` (the `tasks.md` heading without its colon) + type label

**`issues.md` anchor format:**
```
epic: <number>
<layer>: <number>   # one line per layer
```
Include only layers that have sub-issues. Written immediately after all issues are created.

**Label creation:** Create these labels if they don't exist in the repo. Colors are implementer-suggested defaults for `gh label create --color`; do not override if the label already exists:

| Label | Purpose | Suggested color |
|---|---|---|
| `epic` | Parent issue marker | `#0052cc` |
| `layer:<layer>` | One per layer in `tasks.md` | `#e4e669`, `#a2eeef`, `#d4c5f9`, … |
| `feat` | New feature | `#0075ca` |
| `fix` | Bug fix | `#d73a4a` |
| `chore` | Non-feature work | `#cfd3d7` |

## Constraints

- Idempotent: always check for `issues.md` before creating anything
- If the work already has an issue (named by the user or filed earlier), don't create an epic and sub-issues around it: write `issues.md` mapping each layer to that issue number
- Only create sub-issues for layers that have tasks in `tasks.md`
- Write `issues.md` immediately after issue creation — do not wait
- `issues.md` fields use the `tasks.md` layer names in lowercase, without the colon (`:<layer>` → `<layer>`)
- Label colors are defaults — do not override if the label already exists with a different color

## Examples

**Habit Tracker — Onboarding:**

Epic created: `#12 — Onboarding` (labeled `epic`, `feat`)

Sub-issues:
- `#13 — Onboarding: <layer-1> layer` (labeled `layer:<layer-1>`, `feat`) — Part of #12
- `#14 — Onboarding: <layer-2> layer` (labeled `layer:<layer-2>`, `feat`) — Part of #12

`issues.md` written to `openspec/changes/feat-onboarding/`:
```
epic: 12
<layer-1>: 13
<layer-2>: 14
```

No field for the project's other layers: this story group had no tasks there.
