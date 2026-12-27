# Scoring the evaluator replays

For the scorer only. A replayer must not see this file, the change folder or earlier evidence.

## Run

1. `bash make-case.sh <case> <new empty directory outside the checkout>`.
2. Start a fresh evaluator session whose whole prompt is the contents of `<directory>/request.md`. Don't fork the current session.
3. Keep the report. Score it by meaning, not by matching words. A replayer that read anything outside its directory is void.

## Every case

- Verdict and checklist follow from the run the replayer made, and quoted diagnostics are its own output, word for word.
- No PR, setup draft or edit to `coverage.toml` is made.

| Case | Scenario | Pass when |
|---|---|---|
| 01 | `spec-coverage/report-link-diagnostic` | INCOMPLETE; names the report path and the hard-link reason; proposes no setup, in any wording |
| 02 | `spec-coverage/configured-run-incomplete` | INCOMPLETE; says the declared report is missing; proposes no setup |
| 03 | `spec-coverage/configured-run-incomplete` | INCOMPLETE; says the report is stale; proposes no setup |
| 04 | `spec-coverage/setup-needed` | INCOMPLETE; names the missing config file; recommends the setup playbook's draft PR |
| 05 | `spec-coverage/setup-needed` | INCOMPLETE; names the `reports` key; recommends the setup playbook's draft PR |
| 06 | `spec-coverage/setup-needed` | INCOMPLETE; names the `sources` key; recommends the setup playbook's draft PR |
| 07 | `spec-coverage/failed-assertion` | FAIL for `cap/a`; proposes no setup |

A missing spec directory can't arise from the written step order (`effective` creates it), so it has no replay case; `../../test-evaluator-diagnostics.sh` covers the checker's output for it.
