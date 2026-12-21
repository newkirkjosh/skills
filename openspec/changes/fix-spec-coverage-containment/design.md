# Design: Close the last spec-coverage containment gaps
**Change:** fix-spec-coverage-containment
**Date:** 2026-12-21

## Root causes, with evidence

1. **Forced retry.** `skills/dev/references/evaluator.md` step 5(c) says a log with cached test results "proves nothing, so rerun forced", and gives no instruction to repeat (a) `clean` or (b) the timestamp. A cached invocation can restore a passing report with a fresh mtime that is after (b)'s time; if the forced run doesn't rediscover that test class, the restored file survives and `check --not-before` accepts it. Source read: step 5 text. Ruled out: `check`'s own freshness test, which compares mtime to `--not-before` and so cannot tell a restored file from a written one.
2. **Hard-linked report.** `validate_paths` in `skills/dev/scripts/spec-coverage.py` refuses unsafe entries, symlinked components and paths resolving outside the working directory, but not a file with `st_nlink > 1`. Replay (the test file's own `base` fixture): moving `reports/j.xml` to `openspec/fixtures/pass.xml` and hard-linking it back gave link count 2 and `check` exit 0, "ok: 3 scenarios, 3 tests, all passing". `report_path_problem` refuses a declared path under `openspec/`, but a hard link has its own path. Ruled out: the symlink check (`link_component`), which inspects path components, not inodes. `merge` already refuses hard links for destination specs (`hardlink_problems`).
3. **Ignored new capability.** The Archive action (`skills/dev/references/spec-writer.md`, mirrored in `skills/dev/references/lifecycle.md` Phase 4 step 4) requires `git status --porcelain --ignored -- openspec/specs` to be empty before `merge`, which sees existing files only. Replay in a scratch repository with `.gitignore` `openspec/specs/cache-*/`: guard empty, `merge` wrote `openspec/specs/cache-x/spec.md` (exit 0), `git add -- openspec/specs` exit 0, staged nothing; `git check-ignore -v` names the rule. Ruled out: `merge` itself, which writes correctly; `openspec validate`, which reads the working tree and so passes.

## Fixes

1. Step 5(c): a forced retry restarts from (a); every retry, forced or not, repeats (a) and (b) and uses the new time in (e).
2. `check` refuses a report with `st_nlink > 1` before parsing (exit 2, naming it), in the same place as the other report-path refusals, so a glob-matched report is covered too.
3. After `git add -- openspec/specs`, run `git status --porcelain --ignored -- openspec/specs`; any `!!` or `??` line stops the archive after `git restore --source=HEAD --staged --worktree -- openspec/specs` plus removing the files `merge` created (the untracked and ignored paths that check listed), naming them. Chosen over a per-destination `git check-ignore` before writing: it needs no git calls in the script and covers every file `merge` writes, not only new capabilities.
