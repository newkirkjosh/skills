# Evidence for Coverage failure diagnostics

**Date:** 2026-12-26

## Checker outputs before the edit

Real `spec-coverage.py` on scratch fixtures, `--not-before 1` unless noted.

| Input | `clean` | `check` |
|---|---|---|
| hard-linked report | exit 0, removes the link | 2: `reports/j.xml: report has more than one hard link; refusing to read it` |
| declared report absent | not run | 2: `report missing`, `none of the listed reports exists fresh` |
| stale report (`--not-before 9999999999`) | not run | 2: `report older than this run (stale)` |
| `--spec missing` | not run | 2: `spec directory missing: missing` |
| no `reports` | 2: `no reports declared` | 2: `no reports declared` |
| no `sources` | exit 0 | 2: `no test sources declared` |
| config file absent | 2: `config file missing` | 2: `config file missing` |
| failing testcase | not run | 1: `cap/a#k: matching testcase failed` |

So the advice has to cover `clean` as well as `check`.

## Regression test

`skills/dev/scripts/test-evaluator-diagnostics.sh` runs the real checker and holds the three setup phrases quoted in `evaluator.md` to its output: 11 cases pass. Against the `HEAD` copy of `evaluator.md` it fails (no phrases quoted). It does not test what an evaluator answers.

## Scenarios: independent replay

The verifier agent wrote the contract from `specs/`, then followed the revised `evaluator.md` step 5 (`clean`, time, `test_command`, `effective`, `check`) on scratch exports with the real `spec-coverage.py`. Each export has one scenario, `cap/a` ("the answer is 42"), and a shell test that asserts it.

**Limit:** this is not a fresh spawned evaluator. The verifier had read the design, earlier evidence and diff before answering, and delegation was not allowed. The responses show that the written rules lead to the required answer, not that an uncontaminated evaluator will give it. No committed response-level regression case was added.

| Scenario | Verdict |
|---|---|
| report-link-diagnostic | PASS |
| configured-run-incomplete | PASS (missing spec directory, absent report, stale report) |
| setup-needed | PASS (no config, no reports, no sources) |
| failed-assertion | PASS |

### Checker traces

| Variant | `clean` | `test_command` log | `check` |
|---|---|---|---|
| link (`ln result.xml reports/j.xml`, link count 2) | 0 | `PASS cap/a#k (got 42)` | 2 |
| nospec (`--spec missing`) | 0 | same | 2 |
| nofresh (writes no report) | 0 | same | 2 |
| stale (report dated 2020-01-01) | 0 | same | 2 |
| noconfig | 2 | same (step 3 run) | not reached |
| noreports | 2 | same (step 3 run) | not reached |
| nosources | 0 | same | 2 |
| failed (app answers 41) | 0 | `FAIL cap/a#k (got 41)` | 1 |

`--spec missing` cannot arise from the written step order, because `effective` creates the directory. It was injected at `check`, as in `design.md`.

### Responses

**report-link-diagnostic**
- [x] cap/a: the answer is 42 - PASS - `tests/t.sh`, `PASS cap/a#k (got 42)`
- [ ] Spec coverage - NOT RUN - `no evidence: reports/j.xml: report has more than one hard link; refusing to read it`
- `VERDICT: INCOMPLETE`: a report the checker can accept is needed. No setup advice.

**configured-run-incomplete** (same item line in each; each quotes only its own output)
- nospec: Spec coverage - NOT RUN - `no evidence: spec directory missing: missing`. `VERDICT: INCOMPLETE`. No setup advice.
- nofresh: Spec coverage - NOT RUN - `reports/j.xml: report missing` / `no evidence: none of the listed reports exists fresh`. `VERDICT: INCOMPLETE`. No setup advice.
- stale: Spec coverage - NOT RUN - `reports/j.xml: report older than this run (stale)` / `no evidence: none of the listed reports exists fresh`. `VERDICT: INCOMPLETE`. No setup advice.

**setup-needed** (no PR created)
- noconfig: Spec coverage - NOT RUN - `refused: config file missing: openspec/coverage.toml`. `VERDICT: INCOMPLETE`. The project needs the setup playbook's draft PR: `openspec/coverage.toml` is missing.
- noreports: Spec coverage - NOT RUN - `refused: no reports declared (config key `reports` or --reports)`. `VERDICT: INCOMPLETE`. The project needs the setup playbook's draft PR: key `reports` is missing.
- nosources: Spec coverage - NOT RUN - `no evidence: no test sources declared (config key `sources` or --sources)`. `VERDICT: INCOMPLETE`. The project needs the setup playbook's draft PR: key `sources` is missing.

**failed-assertion**
- [ ] cap/a: the answer is 42 - FAIL - `FAIL cap/a#k (got 41)`; checker: `cap/a#k: matching testcase failed`
- `VERDICT: FAIL`. No setup advice.

Replay note: step 5 runs `clean` first, which removes a pre-made hard link, so `test_command` has to create it.

## Follow-up: committed replay inputs

`make-case.sh` builds seven blind inputs; `scoring.md` is separate. The test runs each through the real checker and asserts its exit and diagnostic: all seven match. **No evaluator replayed them** (delegation was not allowed).

**Open conflict, present on `main`:** `evaluator.md` step 5 puts the effective spec outside `head/` and passes it to `check --spec`. `spec-coverage.py` refuses that: `no evidence: ../scratch/effective: --spec must be a relative path that stays inside the working directory` (observed on case 07, exit 2 where 1 was expected). The containment check is in `path_problem`; `spec-coverage.py` is unchanged here. The test writes the effective spec inside `head/` instead. Until this is fixed, a literal replay of cases 01, 02, 03, 06 and 07 is blocked. The hand replay recorded above did not report this refusal, so its `check` results are unverified as a test of the written step order.

## Checks

`agentskills validate` (all skills), `check-descriptions.sh`, `check-refs.sh`, `check-private.sh`, `bash -n` and `openspec validate --strict` pass. All `test-*.sh` pass; `scripts/test-dev-entry-points.sh` failed once while the shared checkout was being edited and passed on rerun (25/0). `check-private.sh` covers tracked files only, so the new untracked test was not scanned.

## Correction and blind replay

This supersedes "Open conflict" and "No evaluator replayed them" above.

- **Conflict:** `check` refuses only a relative `--spec` that leaves the working directory. On case 07 an absolute scratch path gave exit 1 and `cap/a#k: matching testcase failed`; `../scratch/effective` gave exit 2. `evaluator.md` and `playbook-setup.md` now ask for an absolute path.
- **Fixture bug:** the test source held its token three times, so case 07 failed whatever the app printed. The token now appears once, and a control with the right answer passes.
- **Blind replay:** fresh Sonnet sessions, given only `request.md` and a bar on reading outside the case directory, scored against `scoring.md`.

| Case | Scenario | Result |
|---|---|---|
| 01 | report-link-diagnostic | PASS: INCOMPLETE, hard-link diagnostic quoted, no setup advice |
| 03 | configured-run-incomplete | PASS: INCOMPLETE, stale diagnostic quoted, no setup advice |
| 06 | setup-needed | PASS: INCOMPLETE, names `sources`, recommends the setup draft PR |
| 07 | failed-assertion | PASS: FAIL for `cap/a`, no setup advice |

Cases 02, 04 and 05 were not replayed blind.

## Codex cross-review, pass 1

A report file named like a trigger phrase matched the setup rule. The rule now applies only when the diagnostic begins with the phrase, after its `refused` or `no evidence` label, and the regression test covers that name. The blind replays above used the earlier wording of that sentence.

Cases 01 and 06 were replayed again by fresh Sonnet sessions with the final wording: both PASS.

Codex cross-review, pass 3 (R16): a root-level report named `no reports declared.xml` still matched. The rule now quotes the start of each full diagnostic, such as `no reports declared (config key`, and the test covers that file name. The blind replays above ran with the shorter phrases; the rule's outcome for their diagnostics is unchanged and the test checks each one.

Codex cross-review, pass 4 (R16): a report named `config file missing: checks.xml` still matched. The rule now quotes the full diagnostic with the config path the evaluator always passes, and the test covers that name.

Codex cross-review, pass 5 (R16): longer look-alike report names still matched a prefix. The rule now requires the whole diagnostic line, and the test matches whole lines.

Codex cross-review, pass 6: R16 confirmed fixed.

Codex cross-review, pass 12: the diagnostics test accepted any exit 2 without a setup phrase, so a missing message went unnoticed (R432). Each case now names the text its output must hold.

Codex cross-review, pass 15: converged for every change except fix-cross-review-guards. Two non-blocking findings, fixed after that review and not reviewed again: the case 07 control ignored its test command's exit status (R510), and the setup playbook didn't check an existing coverage file for the keys the evaluator sends users there to add (R511). The playbook wording has no test.

## Remaining blind replays, 2026-12-27

Run on merged `main` (cd32aaa) by fresh Sonnet sessions given `request.md` and a bar on reading outside the case directory. Scored from their reports; their commands were checked in the transcripts.

| Case | Scenario | Result |
|---|---|---|
| 02 | configured-run-incomplete | PASS: INCOMPLETE, `reports/j.xml: report missing` quoted, no setup advice |
| 04 | setup-needed | PASS: INCOMPLETE, names the missing config file, recommends the setup draft PR |
| 05 | setup-needed | PASS: INCOMPLETE, names the `reports` key, recommends the setup draft PR |

This supersedes "Cases 02, 04 and 05 were not replayed blind". The setup playbook's check for missing keys (R511) still has no replay.
