# Sprint Contract: Dev cross-review
**Change:** feat-dev-cross-review
**Derived from:** specs/stories.md

## :catalog
Evaluated at: e4aad6fb9b25773c4f316f4c84076838383ec396
Evaluator: fresh isolated evaluator on history-free head/base exports; every manual check (R-1 to R-16, P-1 to P-8, G-1 to G-6, K-1 to K-7, C-1 to C-8, N-1, L-1 to L-4, S-1 to S-5, T-1 to T-4, M-1 to M-5, F-1 to F-6, V-1 to V-9) and every bundled suite (both test-cross-review.sh 111/0, test-dev-state.sh 176/0, test-eval-export.sh 12/0, verify-change 102/0, test-check-refs, test-install, test-pr-evidence). VERDICT: PASS. Its one non-blocking observation (the change folder's `cross-review.md` artifact shares a name with the reference in `lifecycle.md`) was applied by the coordinator as wording in d84ed46.

- [x] Story 1, `/dev review` (R-1 to R-16, P-1 to P-8, G-1 to G-6): route 2 selects `playbook-review.md` by name only, after route 1 and before routes 3–6, with no route renumbered; `/dev review-cache`, wording, `dev` named elsewhere and numbered `team` re-invocations never match; route 1 checks a change-mode review's named change and nothing for document, hosted-triage or bare requests; write scope and Result first, not a coordinator run, never edits the reviewed work or does a service write; a bare `/dev review` asks and writes nothing; procedure deferred to `cross-review.md`.
- [x] Story 2, callers and copies (K-1 to K-7, C-1 to C-8, N-1, L-1 to L-4, S-1 to S-5): `cross-review.md` and the four `cross-review-*.md` references differ from the old skill only in pointers; lifecycle Phases 4 and 5, `completion.md`, `host-adapters.md`, `dev-state.md`, `playbook-discovery.md`, `playbook-learn.md` and `team-preflight.md` point inside `dev`; only the Merge policy and README's `cross-review` row still name the old skill; both scripts byte-identical and mode 755; both suites 111/0.
- [x] Story 3, team preflight (T-1 to T-4): both preflights check `skills/dev/scripts/cross-review.sh`; that line is the only change under `skills/team/`.
- [x] Story 4, Merge policy (M-1 to M-5): one hunk naming both runners and both `test-cross-review.sh` suites as reserved guards; nothing else changed.
- [x] Story 5, frozen folders and provenance (F-1 to F-6, V-1 to V-9): every other old folder and `LICENSE.txt` unchanged; `license:` names the CodeRabbit throttling rule and `metadata.upstream` adds the `816328e` fx-review pin; all skills validate; check scripts, `bash -n` and every suite pass; description 998 bytes; `SKILL.md` 107 lines.
