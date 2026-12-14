# Proposal: Verifiable specs
**Change:** feat-verifiable-specs
**Story group:** none (owner's request: given a spec, `dev` output is shown to be tested against it, scenario by scenario)
**Date:** 2026-12-13

## Scope
`dev` writes OpenSpec requirements with scenarios instead of job-story checkboxes, keeps a living spec under `openspec/specs/` that each change's deltas merge into at archive, and gates evaluation on a bundled checker that proves every scenario has executed, passing tests. RFC-style rationale stays in `design.md`.

## Rationale
Today the change folder only looks like OpenSpec: `specs/stories.md` holds job stories, archiving moves the folder without updating any current spec, and nothing ties a scenario to the tests that prove it. The evaluator maps contract items to tests by reading, so a missing or skipped test for one scenario can pass unnoticed. A per-scenario reconciliation against the test runner's own report closes that gap; duvet was considered and deferred because it traces requirements, not scenarios.

## Out of scope
- Adopting duvet or any requirement-to-code traceability (revisit separately).
- Making the `openspec` CLI a hard dependency; `dev` uses it only when installed.
- Rewriting archived change folders or migrating existing `stories.md` files.
- Applying the new spec format to this catalog's own skills (no living spec for `skills/` in this change).
- Changing `playbook-discovery.md`'s job-story output; job stories stay the discovery format and feed `proposal.md`.
- Test report formats other than JUnit XML.
