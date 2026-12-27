---
name: github
description: "Explicit-use only — invoke when the user explicitly names this skill, or when an active explicitly invoked workflow calls it. GitHub service mechanics through gh and the REST and GraphQL APIs: issues, pull requests, checks and review threads with complete pagination, head-scoped evidence, bounded waits and writes verified by reading them back, plus the tested PR evidence helpers dev and its team playbook use before a guarded merge."
license: MIT (PR evidence helper concepts adapted from fx/skills by Marian Rudzynski; see LICENSE.txt)
metadata:
  type: reference
  upstream: "https://github.com/fx/skills/tree/4b1010d/skills/github"
---

# GitHub

How to carry out a GitHub operation correctly. What to do (scope, issue hierarchy, review policy, when to merge) belongs to the workflow in charge (`dev`, including its `team` playbook) or the user's request, and to the repository's `AGENTS.md`; this skill never decides it.

**Explicit use only.** It runs the operation it was asked for, reads the result back and stops. It never starts `dev` or its `team` playbook, never scaffolds a change folder or spec, and grants no merge permission. A standalone request ("edit issue #12's title", "list the open threads on #34") produces that operation and its readback, nothing more.

## Step 1: Resolve the requested operation

1. Read the user’s request or workflow handoff and the repository’s `AGENTS.md`.
2. Establish the repository and exact target (issue, PR, thread, check or branch). Resolve an ambiguous target before writing.
3. For an outward write, confirm that existing authority covers that action and check repository visibility. A read-only request grants no write authority.

**Result:** one scoped operation and its target, or the missing identity/authority that blocks it.

## Step 2: Load the applicable mechanics

1. Check installed `gh` help and current API documentation as required by Rules.
2. Read only the reference needed: pull requests and feedback, PR evidence/waits, or OpenSpec issue mapping (listed below).
3. For comments, identify the authenticated account and whether the thread author is a bot or human. Prepare multiline bodies in files.

**Result:** the current command/schema and the reference governing this operation.

## Step 3: Collect current state

1. Read the target and every collection needed for the operation, paginating to exhaustion.
2. For PR evidence, pin the head and compare it again after collection. Treat errors, truncation and missing reports as unknown.
3. For a merge, apply Merging below before proceeding. For a wait, use the host’s monitoring contract or the bounded reference helpers.

**Result:** complete, current evidence, or an explicit unknown state that prevents the dependent action.

## Step 4: Execute and verify

Perform only the authorized operation. Read the changed object back and verify the relevant fields. Replies and resolutions are separate writes with separate readbacks. If a write’s outcome is unknown, inspect the target before attempting it again.

**Result:** verified changed state, or a reported failure/unknown outcome; never infer success from exit status alone.

## Step 5: Report and stop

Return the target link or identifier, the observed result and any missing evidence. For reads, answer from the complete collection; for writes, say what the readback verified. Do not create lifecycle artifacts or start another workflow.

## Rules

- **Docs, not memory.** Confirm commands, flags and fields from installed `gh <command> --help`, `gh api` and the GitHub REST and GraphQL docs before the first call. Fields and defaults change.
- **Outward writes need authority.** Creating or editing issues, PRs, labels and comments, replying to or resolving threads, and merging are visible to others. Do them when the user asked for exactly that action or the invoking workflow's authority covers it; otherwise confirm first. Before anything becomes public, check the repository's visibility (`gh repo view --json visibility`).
- **Bodies through files.** Pass every multiline body with `--body-file` (or `-F body=@file` to `gh api`), so Markdown and backticks survive quoting.
- **Read every write back.** After an edit, state change, label, reply or resolve, read the object again and check the field you changed; a zero exit is not proof. Replying and resolving are separate writes; verify each.
- **Paginate to exhaustion.** REST lists page until a short page (`--paginate`, or `per_page` plus `page`); GraphQL connections follow `pageInfo.hasNextPage` and `endCursor`, and nested connections (a thread's comments) need their own pagination. A count that disagrees with `totalCount` or `total_count` is an incomplete read.
- **Unknown is not empty.** A failed, rate-limited or truncated read is unknown, never "no threads", "no checks" or "no reviews". An absent check or reviewer report is unknown, never not configured; only repository or service authority establishes that, and it is recorded with its source.
- **Evidence belongs to one head.** Every check, status and review result is about exactly one commit. Read the PR's `headRefOid` with the evidence and again before using it; a result for another SHA says nothing about the head.
- **Identity.** A reply goes out as the authenticated account (`gh api user --jq .login`). Bot threads (`author.__typename == "Bot"`, or a `[bot]` login) may be replied to and resolved under authority; human threads are left for their authors to resolve.
- **Tokens stay off argv.** `gh` reads its own credentials; a token for a raw call goes in a header from stdin or a file, never on the command line or in a log.
- **Bounded waits, no polling loops.** Use host-native monitoring when it exists; otherwise the waiters below, inside the caller's overall budget.

## References and helpers

- `references/pr-evidence.md`: the PR evidence contract and the read-only helpers in `scripts/` (`pr-status.sh`, `wait-for-ci.sh`, `wait-for-coderabbit.sh`): arguments, exit codes, policy file and what each result does and does not prove. Read before collecting merge evidence or waiting on CI or CodeRabbit.
- `references/pull-requests.md`: opening and updating a PR, posting a review result, and fetching, replying to and resolving hosted feedback. Read before any of those.
- `references/openspec-issues.md`: turning a change folder into a parent issue plus one sub-issue per layer, and the `issues.md` anchor. Read when `dev` reaches issue creation on a GitHub-tracked project.

Callers resolve these paths from this skill's real directory: resolve the loaded skill's symlink, never the project's working directory.

## Merging

Which call merges depends on the caller. Squash only, and a passing report or a status request authorizes neither.

- **`dev`'s `team` supervisor:** follow the sibling `../dev/references/team-merge-gate.md` for the gates, the SHA-guarded REST call, the readback and every refusal. Nothing below is a team merge or a team fallback.
- **Direct merge:** only for a merge the user explicitly requested, never inside a `team` run, on a candidate that passes repository policy and whose base is verified as having no merge queue (below), use `gh pr merge <n> --squash --delete-branch --match-head-commit <sha>`, right after a fresh `pr-status.sh` exit-0 report for that same `<sha>`, with no push in between: the head guard makes the merge fail if a commit slipped in. Never add `--auto` or `--admin`.

Before a direct merge, read the queue setting for this PR; `pr-status.sh` doesn't collect it:

```bash
gh api graphql -f query='query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){pullRequest(number:$n){isMergeQueueEnabled}}}' -f o=<owner> -f r=<repo> -F n=<n> --jq .data.repository.pullRequest.isMergeQueueEnabled
```

Only exit 0 with the output `false` verifies a non-queue target. On `true`, any other output or a failed read, don't merge by any route (the team gate's REST call isn't a fallback): report that the base uses a merge queue, or that its queue status is unknown, and leave the merge to the user. This command can't serve a queued base: `gh` refuses `--delete-branch` there, and the queue, not `--squash`, sets the merge method. An empty rulesets listing proves nothing, since classic branch protection can require a queue too.

An explicitly requested direct merge ("merge #34") runs the same collection `dev`'s completion uses: the policy file verified against repository authority, then `pr-status.sh` for the current head. It reports every repository gate it holds no evidence for as missing (a required converged cross-review, an evaluator result, an unresolved thread) and merges only when the repository's Merge policy grants it and nothing is missing. In a repository whose Merge policy requires review evidence that only a ledger records, a bare merge request with no ledger therefore reports that evidence as missing and stops; `dev` keeps that ledger.

## Gotchas

- A check name alone doesn't identify a required check: a same-named check from another app can't stand in for the configured one. `pr-status.sh` reports each check with its app; compare both with the repository's required checks.
- A PR with zero review threads can still carry findings in review bodies and issue comments. Read those too.
- `--delete-branch` can't delete a local branch checked out in a worktree; leave cleanup to `wt remove`.
- `Closes #<n>` in the PR body closes the issue on merge only when the PR targets the default branch.
