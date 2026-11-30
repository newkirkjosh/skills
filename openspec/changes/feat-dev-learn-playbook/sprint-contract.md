# Sprint Contract: Dev learn playbook
**Change:** feat-dev-learn-playbook
**Derived from:** specs/stories.md

## :catalog
Evaluated at: c607dc74ae1f325d05323744ec2f4449be108fc5
Evaluator: fresh isolated Claude evaluator, history-free head/base exports, paper replays of `specs/manual-checks.md` plus the repository check scripts. VERDICT: INCOMPLETE only for V-9 and P-3, both left to the coordinator and supplied below; every other item PASS.

- [x] Story 1, routing (L-R1 to L-R13): route 2 selects `playbook-learn.md` only for a request starting `/dev learn`, with `note` and `review` picking their modes and anything else the default flow; `/dev team` unchanged; no route renumbered and `skills/dev/scripts` unchanged; wording ("learn from that correction", "use dev to learn …") and numbered `team` re-invocations, even quoting `/dev learn`, never match; route 1 has nothing to check for a learn request.
- [x] Story 1, not a coordinator (L-C1 to L-C5): Roles exempts the `learn` playbook from coordinator duties, binding it only through the real-device-state constraint; Worktrees names its Step 4 edit worktree as an exception; note mode and record-only review create no worktree.
- [x] Story 1, playbook text (L-P1 to L-P8): opens with its write scope and terminal report, no frontmatter, authority ends at the diff and report, inbox location refusals intact.
- [x] Story 1, copy and links (L-D1 to L-D3, L-L1 to L-L3): the playbook matches `skills/learn/SKILL.md` except the write-scope paragraph, the mode-table invocation names and the Example's request line (plus the extraction's leading blank line); `learn-inbox.md` matches `inbox.md` after the repoint; 13 headings identical; every named file resolves in `skills/dev`.
- [x] Story 2 (L-D4, L-D5, V-1 to V-8, V-10 to V-13): `skills/learn/` unchanged; only `README.md`, `skills/dev/SKILL.md`, the two new references and the change folder differ; license line names the learn part; `metadata.upstream` holds the `dev`, `team` and learn (`3de675e…`) pins; `LICENSE.txt` unchanged; `agentskills validate`, `check-descriptions.sh`, `check-refs.sh`, `bash -n` and every script test suite pass; description 666 bytes; `SKILL.md` 102 lines.
- [x] V-9, private terms: supplied by the coordinator: `scripts/check-private.sh` in the git worktree at c607dc7 printed nothing and exited 0; CI re-runs it on the PR.
- [x] Private inbox (P-1 to P-3): P-1 and P-2 PASS by the evaluator; P-3 supplied by the coordinator from the test author's and implementer's reports, both stating they never read, listed or wrote the inbox, and no file names an inbox path.
