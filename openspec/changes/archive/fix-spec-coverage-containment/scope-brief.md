### Scope Brief

- **Playbook:** bug-fix
- **Verbatim request:** "I merged #82, close it out and start #80". Then, asked whether to run it under `/dev`: "Run it under /dev (Recommended)". Then, on the Scope Brief: "Confirmed, go ahead"
- **Interpreted scope:** close the three containment gaps in issue #80. (1) `skills/dev/references/evaluator.md` step 5(c): every retry after a cached run restarts from (a) `clean` and (b) a fresh timestamp. (2) `skills/dev/scripts/spec-coverage.py`: `check` refuses a report file with more than one hard link before parsing it (exit 2, naming the file), with an offline case in `skills/dev/scripts/test-spec-coverage.sh`. (3) `skills/dev/references/spec-writer.md` Archive action and `skills/dev/references/lifecycle.md` Phase 4 step 4: after `git add -- openspec/specs`, `git status --porcelain --ignored -- openspec/specs` must show no `!!` or `??` line; otherwise restore and stop, naming the paths. A scratch-repo replay of each prose fix.
- **Also update:** the mirrored Archive text in `lifecycle.md` Phase 4 step 4; the `spec-coverage.py` docstrings and usage text that list what `check` refuses; any reference that describes `check`'s path refusals.
- **Deliverable type:** mixed (one script guard and its test, prose)
- **Explicitly out of scope:** any other `spec-coverage.py` behaviour (the issue lists exactly three findings); hard links in `clean` (deleting a hard-linked report removes only that name, so it can't credit anything or harm another file); `dev` routing (issue #76, shipped).
- **Size signal:** normal
- **Path:** bounded: fixes to existing guards in one script and three references, no interface change
- **Known-and-accepted:** this repository has no `openspec/coverage.toml` (its tests are bash), so the scenario-coverage check does not run for this change and the evaluator checks scenarios by reading and by trial; one PR, because the repository declares no layers (the layer is named `:catalog` as in earlier changes).
