# Specs: Verifiable specs

## Story 1
When `dev` sets up a change, I want its spec written as requirements with scenarios, so I can verify behaviour against something precise.

### Acceptance criteria
- [ ] `spec-writer.md` writes `specs/<capability>/spec.md` deltas (`## ADDED|MODIFIED|REMOVED|RENAMED Requirements`, `### Requirement:` with RFC 2119 wording, `#### Scenario:` WHEN/THEN) instead of `specs/stories.md` for a new change.
- [ ] Every scenario carries a `<capability>/<slug>` ID, fixed at creation and never reused: as a prefix in its heading, or in an `ID:` line directly under the heading if `openspec validate --strict` rejects the prefix.
- [ ] Job stories, when a discovery artifact supplies them, appear in `proposal.md`'s Rationale, not as requirements.
- [ ] `design.md` keeps the `arch-review.md` output and gains RFC-style Motivation, Alternatives, Drawbacks and Open questions headings where they apply; a `bounded` change keeps its short note.
- [ ] An existing valid `specs/stories.md` folder is preserved and still works through pickup, bug fixes, brief reconstruction, issue creation (`linear` and `github`), test authoring and evaluation.

## Story 2
When a change archives, I want its deltas merged into the living spec in the same PR, so the repository always states current behaviour.

### Acceptance criteria
- [ ] The archive action runs the bundled script's `merge`, which applies each delta to `openspec/specs/<capability>/spec.md` (creating it when absent), then moves the folder, in the one archive commit.
- [ ] MODIFIED replaces the whole requirement block, REMOVED deletes it, RENAMED changes its heading and keeps its scenario IDs.
- [ ] A delta that names a requirement the living spec lacks (MODIFIED, REMOVED, RENAMED), or leaves a duplicate requirement name or scenario ID after any delta (ADDED, MODIFIED or RENAMED), stops the archive and is reported; nothing is written.
- [ ] When the `openspec` CLI is installed, `openspec validate --specs --strict --no-interactive` passes after the merge (not `--all`, which rejects any active legacy `stories.md` folder); when it is not, the run says validation was skipped.
- [ ] The archive path stays `openspec/changes/archive/<feat-name>/` (not the CLI's dated folder), so pickup and Phase 6 still find the change.

## Story 3
When the evaluator runs, I want every scenario proven by executed, passing tests, so a skipped or missing test can't hide behind another one.

### Acceptance criteria
- [ ] The test author gives each test one `<scenario-id>#<key>` token per scenario it covers, in the runner-visible test name, with the key unique among that scenario's tests.
- [ ] The same bundled script computes the effective spec (living spec plus the change's deltas) with the same code `merge` uses, and its `check` reads that spec, the test sources and one or more JUnit XML reports, and fails when a scenario has no token in source, a source token has no matching testcase in the report, any matching testcase is skipped, errored or failing, a token names an unknown scenario, or a report is missing or older than the current run.
- [ ] Tokens follow one grammar (`[a-z0-9-]+/[a-z0-9-]+#[a-z0-9-]*[a-z0-9]`, so a key cannot end in a hyphen), match as whole tokens only (`a/b#k` never matches inside `a/b-c#k`, `a/b#kk` or `a/b#k_x`), and a near-token whose key ends in a hyphen (`a/b#k-`) fails as malformed, in sources and in report testcase names; a token repeated in source fails; output names each offending scenario ID and the reason; it exits 0 only when every scenario passes.
- [ ] The evaluator runs the checker before its verdict; a checker failure makes the verdict FAIL; a missing `openspec/coverage.toml`, or no fresh report at all, makes it INCOMPLETE (a partial report set is a FAIL), and the coordinator's stop suggests the setup playbook's draft PR.
- [ ] The script ships with an offline test covering a pass, a missing test, a skipped test hidden by a passing one, a parameterized test with a failing instance, a second tagged test that never ran beside a passing one, a stale report, whole-token matching, a duplicate ID introduced by MODIFIED, a REMOVED requirement that no longer needs tests, and each refused merge.
- [ ] A testcase whose `status` or `result` attribute is not a passing value (each present attribute is checked, and a blank one is not passing; `notrun` counts as skipped) fails, and a token found only in a report fails when it names an unknown scenario or its testcase did not pass.
- [ ] In a layered change, scenarios assigned to later layers are listed under the change's key in the `[pending]` table of `openspec/coverage.toml` and need no source token until their layer lands; a pending ID fails when it is not in the spec or not on the `Scenarios:` line of a later layer in that change's `tasks.md`.

## Story 4
When a project is set up for `dev`, I want the checks wired into CI, so a PR can't merge with an unproven scenario.

### Acceptance criteria
- [ ] `playbook-setup.md` reports `openspec/coverage.toml` present or missing, drafts it from repository facts (`test_command` with JUnit output, `reports`, `sources`) with a one-line pointer in `AGENTS.md`, opens it as a draft PR on approval, and offers a CI step that runs the test suite with JUnit output, then the checker, and `openspec validate --all --strict --no-interactive` when the project uses the CLI.
- [ ] The evaluator role and the test-author role describe agent-output tests as semantic assertions, negative fixtures and prohibited-side-effect checks, not structure alone.
- [ ] Cross-model review in Phase 4 is asked to confirm that each tagged test's assertions establish its scenario's THEN.
