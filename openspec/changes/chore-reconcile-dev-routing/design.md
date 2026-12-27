# Development workflow migration audit

## Evidence at [the baseline](https://github.com/newkirkjosh/skills/commit/ce81c6e26fb8f16cc3e3278f3dc0d97e0200c07c)

The original mapping is partly superseded. The retired workflow directories are absent and the current routing suite passed 53 checks. Those checks alone do not establish agent behavior.

| Original item | Evidence and disposition |
| --- | --- |
| Team, discovery, review | `skills/dev/references/playbook-{team,discovery,review}.md` exist. The review runner lives under dev. The archived `feat-dev-retire-old-skills/proposal.md` records the fifth migration step. |
| Spec writing and architecture | `spec-writer.md` and `arch-review.md` are internal references. No standalone directories remain. |
| GitHub, Linear and verification | Archived `feat-dev-cross-review/design.md` explicitly retains these single-task skills. They exist in the catalog. |
| Learning | Archived `feat-learn-skill/proposal.md` explicitly reverses the move into dev. Lifecycle Lessons at handoff delegates note capture to the reporting session. |
| Team by task | Archived `feat-dev-task-routing/proposal.md` and the living Team by task and Merge grant requirements replace keyword-only selection with queue approval. The repository Merge policy retains direct user grants and owner-reserved paths. |
| Installation | `scripts/check-refs.sh` reported all references resolve. Both local host catalogs resolved all current skill links to the main checkout with no retired workflow links. External configuration history was not verified. |

`bash skills/dev/scripts/test-task-routing.sh` reported 53 passed and 0 failed. Inspect the archived files under `openspec/changes/archive/`. Verify unrelated catalog changes separately before attributing them to the migration.

## Proposed change

Retain the existing team and merge requirements by reference. Add coverage for entry-point ownership and handoff boundaries only. Compare the original checklist to the archived decisions when recording disposition. Keep any unverified external follow-up visible. Do not infer permission to close the issue from passing structure checks.

## Verification plan

- [dev-routing/final-only-handoff] Replay the correction with a final-message-only host. Check the full response, zero learning calls and an unchanged isolated inbox against the reporting rule in `skills/dev/references/lifecycle.md`.

- [dev-routing/workflow-inventory] Use the installer test’s disposable checkout, resolve each internal file and compare both destination listings. Never repoint live links.
- [dev-routing/standalone-helpers] Replay one read-only request per helper with stubbed services. Assert the selected skill, absence of lifecycle state and zero remote mutations.
- [dev-routing/learn-handoff] Use an isolated inbox and ordered event log. Check the single record, reporting order and absence of review mode. Repeat with no correction and assert no record.
