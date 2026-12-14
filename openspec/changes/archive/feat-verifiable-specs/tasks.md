# Tasks: Verifiable specs
**Change:** feat-verifiable-specs
**Date:** 2026-12-13

## :catalog
- [ ] Check `openspec validate --strict` against a scenario heading with the `[capability/slug]` prefix; record the result and pick the heading or `ID:` line form.
- [ ] `skills/dev/scripts/spec-coverage.py` (`effective`, `merge`, `check --config`; stdlib incl. `tomllib`, `python3 -I`) and `skills/dev/scripts/test-spec-coverage.sh` with offline fixtures: all pass; missing test; skipped test hidden by a passing one; parameterized test with a failing instance; a second tagged test that never ran beside a passing one; a stale report; whole-token match (`a/b#k` vs `a/b-c#k`, `a/b#kk`, `a/b#k_x`); a token repeated in source; a duplicate ID introduced by MODIFIED; REMOVED requirement no longer needing tests; MODIFIED/REMOVED/RENAMED of a missing requirement and a duplicate ADDED, each refused with nothing written; config read from TOML with flag overrides; a missing config file reported.
- [ ] `spec-writer.md`: artifacts table, Step 3 and templates for `specs/<capability>/spec.md` deltas with slug IDs; job stories into `proposal.md` Rationale; RFC-style headings in `design.md`; archive action runs `merge` then `git mv` in one commit, stops on refusal, runs `openspec validate` when available; `stories.md` compatibility; updated example.
- [ ] `lifecycle.md` Phase 3: evaluator runs `effective` and `check`; Phase 4 step 4: archive commit runs `merge`.
- [ ] `test-author.md`: one `<scenario-id>#<key>` token per covered scenario in each test name; agent-output tests use semantic assertions, negative fixtures and prohibited-side-effect checks.
- [ ] `evaluator.md`: run `check --config openspec/coverage.toml` before the verdict; a failing check is FAIL; a missing file or report is INCOMPLETE naming it. `lifecycle.md` Phase 3 step 7: on that INCOMPLETE, suggest the setup playbook's draft PR.
- [ ] `cross-review.md` change-mode prompt: confirm each tagged test's assertions establish its scenario's THEN.
- [ ] `playbook-setup.md`: audit and draft `openspec/coverage.toml` plus its `AGENTS.md` pointer line, open it as a draft PR on approval, and offer the CI step (tests with JUnit output, `check`, `openspec validate` when used).
- [ ] `playbook-bug-fix.md` and `scope-brief.md`: write or read requirements with scenarios as well as `stories.md`.
- [ ] `skills/linear/references/openspec-issues.md` and `skills/github/references/openspec-issues.md`: read requirements and scenarios as well as `stories.md`.
- [ ] Run the catalog checks in `AGENTS.md` Testing; replay `/dev spec` on a scratch repository, and a stories-only folder through pickup.
