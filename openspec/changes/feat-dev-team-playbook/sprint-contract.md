# Sprint Contract: Dev team playbook
**Change:** feat-dev-team-playbook
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 39ccbe9c8654ebbc68cd2ee94893ce7dae39fe25
Evaluator: fresh isolated Claude (`medium` tier) evaluator, history-free head/base exports, paper replays of `specs/manual-checks.md` plus the repository check scripts. Re-run by a fresh evaluator after each Codex fix batch (pass 1 at 4d79d3e, pass 2 at 83d34c8, pass 3 at 6f374c3, pass 4 at 36edcab, pass 5 at 74cf6bd and 39ccbe9): VERDICT: INCOMPLETE on V-9 only (the private-terms check needs a git checkout); V-9 then supplied by the coordinator, labelled below. The first evaluation at 5ee1d3f and those at 4d79d3e, 83d34c8, 6f374c3, 36edcab and 74cf6bd had the same result.

- [x] Story 1, routing (T-R1 to T-R10): route 2 selects `playbook-team.md` only for a request starting `/dev team`, after the interrupted-sync check and before every other route; parallel or batch wording and numbered `team` re-invocations never match; status asks and cited route numbers unchanged.
- [x] Story 1, copy (T-D1 to T-D5, T-P1 to T-P3): the playbook and three references match `skills/team/` except the opening write-scope line, two `/dev team` wording swaps and the stated link repoints; headings identical; no frontmatter; authority ends at the handoff.
- [x] Story 1, batch interrupted sync and supervisor role (T-R3, T-R4, T-R4b, T-R4c): route 1 resolves every change a `/dev team` request selects (named or indirect) read-only, reading only the playbook's scope step and lifecycle Entry detection for it, and applies both checks (the sync journal, and MERGE_HEAD in every existing layer worktree) before route 2 loads; under the playbook the session is the supervisor, and the coordinator-only rules bind its workers.
- [x] Story 1, links and run state (T-L1 to T-L5): every named file resolves in `skills/dev`; no `../` or `skills/team` path; run state still `<common git dir>/team/`.
- [x] Story 2 (M-1 to M-12, M-2b, T-D6, T-D7): invocation boundary and Merge policy name both `team` entries as starters and mergers; the playbook's merge gate counts only a policy that names the playbook (M-2b); every other playbook stops at merge-ready; Merge policy gates and hand-back paths unchanged; `skills/team/` unchanged (`diff -r` exit 0); nothing outside the allowed set changed.
- [x] Story 3 (V-1 to V-8, V-10, V-11): license line names the team part; `metadata.upstream` holds the `dev` and `team` URLs pinned at `4b1010d`; `LICENSE.txt` identical and unchanged; `agentskills validate`, `check-descriptions.sh`, `check-refs.sh`, `bash -n` and all six script test suites pass; `SKILL.md` 98 lines.
- [x] V-9, private terms: supplied by the coordinator, not the evaluator: `scripts/check-private.sh` in the git worktree at 5ee1d3f, 4d79d3e, 83d34c8, 6f374c3, 36edcab and 39ccbe9 printed nothing and exited 0; CI re-runs it on the PR.
