# Retirement evidence: old folders against `dev`

Taken at base `7698114` (`origin/main`), before any deletion. Reproduce with `git show 7698114:<path>`.

## Method

- `cmp` for the scripts and license files.
- For each Markdown file, every sentence of the old file that does not appear in its `dev` counterpart was listed and paired with the closest sentence there, and each pair was read.

## Result

| Old file | In `dev` | Differences |
|---|---|---|
| `team/SKILL.md` | `references/playbook-team.md` | frontmatter; **Write scope** paragraph added; "this skill" and `team` invocations became `/dev team`; reference names took the `team-` prefix; `../dev/` prefixes dropped |
| `team/references/merge-gate.md` | `references/team-merge-gate.md` | pointers; one added rule: a Merge policy must name the playbook |
| `team/references/preflight.md` | `references/team-preflight.md` | pointers; the runner path is described from `dev`'s own directory |
| `team/references/run-state.md` | `references/team-run-state.md` | none |
| `learn/SKILL.md` | `references/playbook-learn.md` | frontmatter; **Write scope** paragraph added; `learn note`/`learn review` became `/dev learn …`; `inbox.md` became `learn-inbox.md`; `cross-review` became `cross-review.md`; the worked example names the playbook |
| `learn/references/inbox.md` | `references/learn-inbox.md` | `/dev` prefix on the two modes |
| `discovery/SKILL.md` | `references/playbook-discovery.md` | frontmatter; its explicit-use sentence replaced by the playbook's **Write scope** and route; sibling skill names became `dev` routes and reference files |
| `spec-writer/SKILL.md` | `references/spec-writer.md` | frontmatter; `arch-review` became `arch-review.md`; the trigger phrase "set up spec-writer for X" replaced by `/dev spec <feat-name>`; `/dev spec` write scope and checks added; the artifact steps (`proposal.md`, `specs/stories.md`, `tasks.md`) now write a file only when it is missing or invalid |
| `arch-review/SKILL.md` | `references/arch-review.md` | frontmatter; **Write scope** paragraph added; explicit-use sentence replaced by its callers |
| `cross-review/SKILL.md` | `references/cross-review.md` | frontmatter; explicit-use sentence replaced by a Callers line, which drops the old "(`dev`, `discovery`, or the user)" list; reference names took the `cross-review-` prefix; "this skill's real directory" became `dev`'s; the host adapters pointer names `host-adapters.md` |
| `cross-review/references/review-continuity.md` | `references/cross-review-review-continuity.md` | none |
| `cross-review/references/coderabbit.md` | `references/cross-review-coderabbit.md` | none |
| `cross-review/references/codex.md` | `references/cross-review-codex.md` | one pointer |
| `cross-review/references/claude.md` | `references/cross-review-claude.md` | one pointer |
| `cross-review/scripts/cross-review.sh` | `scripts/cross-review.sh` | byte-identical (`cmp`) |
| `cross-review/scripts/test-cross-review.sh` | `scripts/test-cross-review.sh` | byte-identical (`cmp`) |
| `team/LICENSE.txt`, `learn/LICENSE.txt` | `LICENSE.txt` | byte-identical (`cmp`) |

Provenance: `dev`'s `metadata.upstream` already lists the `team` and `learn` pins (`4b1010d`, `3de675e`); no other deleted skill declared one.

## Dependency of the design's step 2

The owner's global instructions already point lesson records at `dev`'s `references/learn-inbox.md` and `/dev learn review` (read from the applied file on 2026-12-06), and the installed `dev` resolves to a main checkout at `7698114`.
