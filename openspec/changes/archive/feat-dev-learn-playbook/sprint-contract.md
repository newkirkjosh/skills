# Sprint Contract: Dev learn playbook
**Change:** feat-dev-learn-playbook
**Derived from:** specs/stories.md

## :catalog
Evaluated at: 95dc3a66fa46b93e49424a28665ae48938170b4d
Evaluator: fresh isolated Codex evaluator, history-free head/base exports, all manual paper replays and all bundled offline suites PASS. Privacy script supplied separately by coordinator (exit 0); evaluator independently scanned export patterns. VERDICT: PASS with coordinator privacy evidence.

- [x] Story 1, routing (L-R1 to L-R13): route 2 selects `playbook-learn.md` only for a request starting `/dev learn`, with `note` and `review` picking their modes and anything else the default flow; `/dev team` unchanged; no route renumbered and `skills/dev/scripts` unchanged; wording ("learn from that correction", "use dev to learn …") and numbered `team` re-invocations, even quoting `/dev learn`, never match; route 1 ignores unrelated state and checks both guards for explicitly selected existing change edit worktrees.
- [x] Story 1, not a coordinator (L-C1 to L-C5): Roles exempts the `learn` playbook from coordinator duties, binding it only through the real-device-state constraint; Worktrees names its Step 4 edit worktree as an exception; note mode and record-only review create no worktree.
- [x] Story 1, playbook text (L-P1 to L-P10): opens with its write scope and terminal report, no frontmatter, authority ends at the diff and report, inbox location refusals intact.
- [x] Story 1, copy and links (L-D1 to L-D3, L-L1 to L-L3): the playbook matches `skills/learn/SKILL.md` except the write-scope paragraph, the mode-table invocation names and the Example's request line (plus the extraction's leading blank line); `learn-inbox.md` matches `inbox.md` after the repoint; 13 headings identical; every named file resolves in `skills/dev`.
- [x] Story 2 (L-D4, L-D5, V-1 to V-8, V-10 to V-13): `skills/learn/` unchanged; only `README.md`, `AGENTS.md` (authorized Merge policy terminal-report clause), `skills/dev/SKILL.md`, the two new references and the change folder differ; license line names the learn part; `metadata.upstream` holds the `dev`, `team` and learn (`3de675e…`) pins; `LICENSE.txt` unchanged; `agentskills validate`, `check-descriptions.sh`, `check-refs.sh`, `bash -n` and every script test suite pass; description 666 bytes; `SKILL.md` 102 lines.
- [x] V-9, private terms: supplied by the coordinator: `scripts/check-private.sh` in the git worktree at c607dc7 printed nothing and exited 0; CI re-runs it on the PR.
- [x] Private inbox (P-1 to P-3): P-1 and P-2 PASS by the evaluator; P-3 supplied by the coordinator from the test author's and implementer's reports, both stating they never read, listed or wrote the inbox, and no file names an inbox path.

- [x] Review fixes L-P9/L-P10: non-lifecycle playbooks stop at their own reports, and separately authorized outside-catalog edits remain permitted. Fresh paper replays PASS at the evaluated SHA.
- [x] Fresh verification: 11 skill validators; description, refs and syntax checks; all six shell suites PASS (cross-review 111/0, export 12/0, verify-change 102/0). Coordinator reran every required local check successfully. Private inbox never accessed.

- [x] L-P11: fresh isolated evaluator replays the self-correction example and selects the active dev playbook; all prior checks and six suites PASS again. L-P11 supersedes the historical copy expectation; c4c8529 aligns that expected-hunk sentence without changing shipped prompts.

- [x] L-R14 fresh isolated evaluation PASS: MERGE_HEAD and unfinished selected-worktree journal each stop before route 2 without writes or TEAM line; neither guard permits learn. All 54 manual cases, 11 validators and six offline suites passed.

- [x] Hosted-review fixes (manual-check scratch dir, L-D5 archive path, learn's lifecycle-state limit versus selected-worktree edits): fresh isolated evaluator PASS at 95dc3a6; every L-R, L-C, L-P, L-D, L-L and V case plus all six offline suites passed (cross-review 111/0, export 12/0, verify-change 102/0). V-9 supplied by the coordinator: `scripts/check-private.sh` exit 0 in the worktree at 95dc3a6. P-1 history half and P-3 supplied by the coordinator: no report or command in this run read, listed or wrote the inbox.

Cross-review: Codex, round 1 converged at 0f1aef0 after 4 passes; round 2 (hosted-review fixes) converged at 843905f after 1 pass (merge base 9ea224e359b31198bebed7ac9054f76dddb25d30).
