# Coverage failure diagnostics

## Evidence at [the baseline](https://github.com/newkirkjosh/skills/commit/ce81c6e26fb8f16cc3e3278f3dc0d97e0200c07c)

Step 5 of `skills/dev/references/evaluator.md` prescribes setup for every exit 2. Three checker runs returned that same status for distinct reasons.

In a scratch directory create empty `spec/`, `tests/` and `reports/`. Set `sources=["tests/*.sh"]` and `reports=["reports/j.xml"]` in `c.toml`. Hard-link a file containing `<testsuite/>` to `reports/j.xml`. Run the catalog's `python3 -I <script> check --spec spec --config c.toml --not-before 1` with `skills/dev/scripts/spec-coverage.py`.

- Full config gave `no evidence: reports/j.xml: report has more than one hard link; refusing to read it`.
- Omitting reports gave ``no evidence: no reports declared (config key `reports` or --reports)``.
- With full config and `--spec missing`, the result was `no evidence: spec directory missing: missing`.

The checker already distinguishes the causes. No evaluator session was run.

## Proposed change

Revise step 5 and its report guidance. Preserve the diagnostic even when no remedy is known. Apply setup advice only on evidence of absent declarations or file. Treat an absent report on disk separately from an absent declaration.

## Verification plan

- [spec-coverage/report-link-diagnostic] Replay the linked fixture with a fresh evaluator. Assert the verdict, diagnostic and absence of a setup proposal.
- [spec-coverage/configured-run-incomplete] Run both variants and compare each response with its own checker output.
- [spec-coverage/setup-needed] Exercise each omission independently. Check advice without creating a PR.
- [spec-coverage/failed-assertion] Supply a fresh failing JUnit result and assert the scenario ID and FAIL verdict.

Replay inputs are built by `skills/dev/scripts/replay/evaluator-diagnostics/make-case.sh`; `scoring.md` beside it is for the scorer only.
