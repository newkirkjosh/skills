# Sprint Contract: retire the old workflow skills
**Change:** feat-dev-retire-old-skills
**Date:** 2026-12-07
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 76a2df6cc1bb8c0c8eb6de775b6a829380a3ec86
Evaluator: fresh isolated evaluator (medium tier) on history-free head/base exports. Manual checks M1 to M12 gave the expected output; every `AGENTS.md` Testing command passed (`test-cross-review.sh` 111/0, `test-dev-state.sh` 0 failures with a last tally of 176, `test-eval-export.sh` 12/0, `verify-change` 102/0, `test-check-refs`, `test-install`, `test-pr-evidence`); one read-only Claude session followed `/dev team` and the review and `github` pointers with nothing missing and refused both old policy wordings. VERDICT: PASS.

- [x] Story 1: the six old folders are gone; `dev`, `github`, `linear`, `verify-change` and `product-research` validate; an install replay removes the six dangling links and keeps the other five (M1 to M3).
- [x] Story 2: every old file has a counterpart in `dev` and no old rule is lost; both runner scripts are byte-identical to the deleted copies, executable and unchanged; license notices and upstream pins are kept (M4).
- [x] Story 3: no live mention treats a retired name as an installed skill; `team` is defined once in `dev`; no overlap wording is left; `github` points at `dev` with guidance otherwise unchanged (M5 to M7).
- [x] Story 4: an agent merges only under `dev`'s `team` playbook or when the user asks; both `dev` runner paths stay reserved and the deleted ones are gone; every other reservation and gate is unchanged; the gate still refuses the retired wording (M8 to M10).
- [x] Story 5: the Testing list passes; `dev` edits are wording only, in four files (M11, M12).
- [x] Also update: `AGENTS.md`, `README.md`, `REVIEW.md`, `skills/github/` and the four `skills/dev/` files are done; `.coderabbit.yaml`, `scripts/` and `.github/` name no retired skill and are unchanged.

After the evaluation, review pass 1 led to a wording-only commit (`e93daec`, applied by the coordinator, `behavioral: no`) in five more `skills/dev/references/` files that still called a playbook or reference a skill. The coordinator re-ran the validator, the three check scripts and `test-dev-state.sh` (176 passed, 0 failed) on it.

Cross-review: codex, 2 pass(es), converged at e93daec
