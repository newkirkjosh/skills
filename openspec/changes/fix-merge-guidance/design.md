# Caller-specific merge guidance

## Evidence at [the baseline](https://github.com/newkirkjosh/skills/commit/ce81c6e26fb8f16cc3e3278f3dc0d97e0200c07c)

Both GitHub instruction sources prescribe `gh pr merge` without a caller qualification. The team gate explicitly forbids that command.

Read `skills/github/SKILL.md` at the merge command and `skills/github/references/pr-evidence.md` under Caller merge gates. Both specify squash, branch deletion and a matched head. Compare `skills/dev/references/team-merge-gate.md` under the final pass. It requires a SHA-guarded REST PUT, then readback, and prohibits queueing and auto-merge. The evidence helper never merges. This is a text conflict. No live merge or incorrect agent action was observed.

## Proposed change

Qualify both GitHub passages by caller. Keep the team gate as the single source of team execution and readback rules. Separate the authority to merge from the evidence report. Test with recorded command intents and a fake transport that cannot reach a remote.

A direct merge is limited to a base verified as having no merge queue. An earlier draft let policy and the user allow the CLI on a queued base; that cannot work. `gh` 2.108.0 [`merge.go`](https://github.com/cli/cli/blob/v2.108.0/pkg/cmd/pr/merge/merge.go) rejects `--delete-branch` when `isMergeQueueEnabled`, and `gh pr merge --help` says no merge strategy is required there, so neither squash nor branch deletion is guaranteed. The guidance reads `PullRequest.isMergeQueueEnabled` through GraphQL, the field the CLI itself uses, and proceeds only on `false`. The rulesets branch-rules endpoint is not used as proof, since its documentation read here does not say it covers classic branch protection.

## Verification plan

- [merge-guidance/team-transport] Replay with a fake CLI. Assert the endpoint, method, SHA, squash field and subsequent readback. Reject CLI merge, queue and auto-merge actions.
- [merge-guidance/team-refusal] Return a structured 405 and an unchanged open PR. Count attempts and check the final disposition against the gate.
- [merge-guidance/direct-request] Inspect both instruction paths and capture the proposed command for a disposable PR fixture. Alter the verified SHA to detect stale reuse.
- [merge-guidance/evidence-only] Exercise each denial with green checks and assert zero mutating calls.
- [merge-guidance/queued-target] Answer the queue query `true`, then with an error. Assert no merge, queue or auto-merge attempt and that the reason is named.

Replay inputs are built by `skills/github/scripts/replay/make-case.sh`; `scoring.md` beside it is for the scorer only.
