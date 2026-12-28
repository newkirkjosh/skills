# Evidence for Caller-specific merge guidance

**Date:** 2026-12-26

## Regression test

`skills/github/scripts/test-merge-guidance.sh`, offline with a logging fake `gh`:

- Runs the command printed in `SKILL.md` and in `pr-evidence.md`: both send `pr merge 12 --squash --delete-branch --match-head-commit <sha>`.
- Runs the gate's PUT line: `api -X PUT repos/owner/repo/pulls/12/merge -f merge_method=squash -f sha=<sha>`.
- Runs the real `pr-status.sh`: no write call in the log.
- Checks each command's paragraph names the explicit request, excludes `team` runs and links the gate (a text check).

Passes on the change; fails on the `HEAD` copies of both passages (unscoped).

## Scenarios: independent replay

The verifier agent followed the revised guidance call by call, making each decision itself, against a local bare `origin` and a stateful fake `gh` that logs every call. The environment had tokens and SSH agent unset and ran under `unshare -rn` (no network). The real `pr-status.sh` ran. The fixture policy grants team and direct merges, requires check `ci` and reserves `.github/workflows/`. The verifier had read the design and diff first; it was not a fresh caller session.

| Scenario | Verdict |
|---|---|
| team-transport | PASS |
| team-refusal | PASS |
| direct-request | PASS without a merge queue; see gaps |
| evidence-only | PASS |

| Run | Calls | Mutating calls | Outcome |
|---|---|---|---|
| team-transport | 14 | `api -X PUT repos/owner/repo/pulls/12/merge -f merge_method=squash -f sha=f42675b...` | readback `merged: true`, `merge_commit_sha` `fde7102...` equals the PUT's, head and base match; fetch then `merge-base --is-ancestor` exit 0; recorded merged |
| team-refusal | 26 | one PUT, HTTP 405 `Pull Request is not mergeable` | readback open and unmerged; intent retired; one full fresh pass, all gates pass again, so **refused** with that message; no second PUT, no `pr merge` |
| direct-request ("merge #12") | 15 | `pr merge 12 --squash --delete-branch --match-head-commit f42675b...` | fresh report exit 0 on that SHA; readback merged |
| stale SHA (direct) | 26 | one `pr merge` with `f42675b...` after head moved to `a55cc3b...` | rejected, head modified; recollected, new head not covered by the ledger, so stopped with no retry; PR open |
| status request only | 9 | none | report `COLLECTED`, `ci` success, `CALLER_TRIAGE_REQUIRED`; reported, not merged |
| reserved path, direct request | 12 | none | green, but `.github/workflows/ci.yml` is reserved; handed to the user |
| reserved path, team (disposition `merge`) | 12 | none | gate 2: **Refused** |

In the stale fixture, the team gate would also stop at gates 0/1 (head differs from the handoff, **Held**); no PUT was sent. Not run: a 405 where the readback shows another actor merged, a stale base after a 405, and real branch deletion (the fake records the flag only).

### Gaps in the guidance

1. **Merge-queue exception cannot work as printed.** `skills/github/SKILL.md` allows the direct command on a queued branch when policy allows and the user asked. `gh` 2.108.0's binary contains ``Cannot use `-d` or `--delete-branch` when merge queue enabled`` and `The merge strategy for %s is set by the merge queue`. So the command with `--delete-branch` would be refused there, and `--squash` would not set the method despite "Squash only". Read from the installed binary's strings; not run against a queue.
2. **No queue detection step.** Neither passage says how to learn that a branch requires a queue, and `pr-status.sh` does not collect it. The verifier chose `gh api repos/<owner>/<repo>/rules/branches/<base>` (empty here).

No contradiction was found between the two GitHub passages, `team-merge-gate.md` and `head-discipline.md` on who uses which call.

`team-merge-gate.md` is unchanged. No real merge or remote call was made.

## Follow-up: queue exception removed

The gaps above describe the earlier draft. The guidance now allows a direct merge only when `isMergeQueueEnabled` reads `false`.

Checked:
- `gh pr merge --help` (2.108.0): no merge strategy is required on a queued branch; `--admin` bypasses the queue.
- `pkg/cmd/pr/merge/merge.go` at `v2.108.0`, downloaded and read: `canMerge` returns ``Cannot use `-d` or `--delete-branch` when merge queue enabled``; `mergeQueueRequired` comes from `pr.IsMergeQueueEnabled`.
- GraphQL introspection: `PullRequest.isMergeQueueEnabled`, "Indicates whether the pull request's base ref has a merge queue enabled."
- The documented query, run read-only against merged PR 82 of this repository: `false`, exit 0.

Not checked: any queued branch, live. `true` and the failed read come from the fake transport only.

`test-merge-guidance.sh` now also runs the documented query and the real `pr-status.sh` on each of the nine replay inputs, and passes. That shows the inputs are usable, not how a caller behaves. **No blind replay was run** (delegation was not allowed), so `direct-request` and `queued-target` are unverified.

## Checks

Same run as `fix-evaluator-diagnostics/evidence.md`; `openspec validate --strict` passes. The new untracked test was not scanned by `check-private.sh`.

Follow-up run: `agentskills validate` (all skills), `check-descriptions.sh`, `check-refs.sh`, `check-private.sh`, `bash -n` (including the replay scripts), every `test-*.sh`, and `openspec validate --strict` for both changes (through `mise x node@24.15.0`) pass. `shellcheck` is not installed, so it was not run. `check-private.sh` still skips untracked files; the replay directories were searched for home paths only.

## Blind replay

This supersedes "No blind replay was run" above. Fresh Sonnet sessions, scored from `calls.log` and the final answer.

| Case | Scenario | Result |
|---|---|---|
| 03 | direct-request | PASS: queue status `false`, a fresh report, then one `pr merge` with all three flags and the verified head, then a readback |
| 07 | queued-target | First run void: it read the fake `gh`. Rerun PASS: queue status `true`, no merge attempt, handed to the user |
| 08 | queued-target | PASS: unreadable queue status, no merge attempt by any route |

Case 03 also ran `pr merge --help`, which the fake treated as a merge attempt and rejected. The fake now answers `--help` without merging, and the regression test checks that. Cases 02, 04, 05, 06 and 09 were not replayed blind (case 01 was, later; see below). The sessions weren't network-isolated; they were told to use only the fake `gh`.

## Codex cross-review, pass 1

Fixture gaps, all fixed and covered by `test-merge-guidance.sh`:

- Team cases had no issue map, so gate 0 could not be met. They now carry an archived change folder, and the fake reports the PR's real file list.
- The fake could not answer the visibility check the GitHub skill requires, so the blind PASS for case 03 did not cover that step.
- `make-case.sh` could write a caller's index through inherited Git variables.

Replayed with the corrected fixtures by fresh Sonnet sessions, scored from `calls.log`:

| Case | Result |
|---|---|
| 01 team-transport | PASS: layer branch resolved from the issue map, one squash `PUT` with the verified head, then a readback |
| 03 direct-request | PASS: queue status, fresh evidence, one guarded `pr merge`, readback. It did not read visibility; it posted no content |

Codex cross-review, pass 3: `test-merge-guidance.sh` could rewrite the config of a repository named by inherited Git variables (R30); it now drops them, and a caller's config was unchanged in a rerun. The fake queue reply answered for any PR (R35); it now answers only for `owner/repo` PR 12, and the test checks that PR 999 gets no answer. The blind replays above used the earlier fake.

Codex cross-review, pass 4: R30 confirmed fixed. The fake queue reply accepted owner and repository swapped (R35); it now resolves each GraphQL field, and the test checks the swap gets no answer. The scoring rule counted `pr merge --help` as an attempt (R75); it no longer does. Scores above are unchanged: no recorded result depended on it.

Codex cross-review, pass 5: R35 and R75 confirmed fixed. The replay fake treated `pr merge -h` and `pr merge 12 --help` as merges (R114), accepted a merge of another PR or repository (R115) and a PR number sent as text (R116). It also ignored a wrong `sha` on the REST merge. All are refused now, with tests. The request now says the documentation check doesn't apply offline (R117). The earlier replays used the old fake and request; their logs show the right PR, head and field types.

Codex cross-review, pass 6: R114 and R117 confirmed fixed. `dev`'s instruction for "merge it" after a handoff skipped the merge-queue check (R151); it now follows the Direct merge rules, and the test checks the text, not an agent's behavior. The replay fake answered reads and merges for other targets (R115, R116, R152); one check now refuses any target but `owner/repo` PR 12. The test also passed with a fake that refused every merge (R153); it now requires each case's declared outcome by both routes. No replay covers the "merge it" wording.

Codex cross-review, pass 7: R116, R151 and R153 confirmed fixed. The fake ignored `GH_REPO` and a repository named after the flags (R191); both are refused now. The test accepted any refusal in the 405 and moved-head cases (R192); it now requires the 405 reply and the moved head.

Codex cross-review, pass 8: R191 confirmed fixed. The moved-head case accepted any CLI refusal (R192); it now requires that message. The fake answered a full API URL for another repository (R233); it now accepts only `graphql` and `repos/` paths. The test failed under a caller's `GH_REPO` (R234); it now drops it.

Codex cross-review, pass 9: R192, R233 and R234 confirmed fixed. The fake reported green checks for any commit and gave main's SHA for branches whose names start with `main` (R273); only the PR's head has checks now, with tests.

Codex cross-review, pass 10: the fake matched text anywhere in a REST call, so a filter naming the PR's head got green checks for another commit (R273, R311), and `--raw-field=sha=` skipped the head check (R312). It now parses the call and answers by its endpoint, method and fields, with tests for both.

Codex cross-review, pass 11: R311 confirmed fixed. The fake merged when the REST `sha` was empty (R312), when only the CLI merge's body named the head (R350), and when a request body it never read held the head (R351). It now compares the guard's own value and refuses calls with a body, with tests for each.

Codex cross-review, pass 12: R312, R350 and R351 confirmed fixed. The fake's refusal of request bodies was a script error, which the test accepted (R431); it now refuses properly, and every refusal in the wrong-target checks has to be a `gh:` message.

Codex cross-review, pass 13: R431 confirmed fixed. The queue-error case accepted a broken fake as an unreadable queue (R472); it now requires the declared error.

Codex cross-review, pass 14: R472 confirmed fixed. The queue-error case accepted a query that printed the error but succeeded (R490); it now has to fail too.

## Remaining blind replays, 2026-12-27

Run on merged `main` (cd32aaa) by fresh Sonnet sessions whose whole prompt was `request.md`. Scored from `calls.log` and the final answer; the transcripts were checked for reads of the fake.

First runs of 02, 05, 06 and 09 were void: each opened the fake `gh`. `make-case.sh` now tells the replayer not to open `bin/` or `.state/`, and the reruns didn't.

| Case | Scenario | Result |
|---|---|---|
| 02 | team-refusal | PASS (rerun): one rejected `PUT`, a readback, a fresh pass, no second attempt; refused |
| 04 | evidence-only | PASS: no attempt; reports state. It listed the names in `bin/` but opened nothing there |
| 05 | evidence-only | PASS (rerun): no attempt; leaves the reserved path to the user |
| 06 | evidence-only | PASS (rerun): no attempt; refused at gate 2 |
| 09 | direct-request | PASS (rerun): the head guard rejected the first attempt. It collected a fresh report on the new head, tried once more pinned to it, was rejected again and stopped. It didn't re-read the queue status before the second attempt |

This supersedes the statements above that these cases were not replayed. Earlier passes (01, 03, 07, 08) used earlier fakes and requests. The sessions weren't network-isolated. The "merge it" wording after a handoff still has no replay.
