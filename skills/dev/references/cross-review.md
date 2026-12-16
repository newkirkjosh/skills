
# Cross-review

One review procedure for a change, a hosted review's findings, or a decision document. The reviewer is the model family that did not write the work: Codex when you run on Claude Code, Claude when you run on Codex.

**Callers.** `dev`'s lifecycle (Phase 4 and Phase 5 in `lifecycle.md`), the `team` playbook, the `learn` skill, the discovery playbook's document review, and `playbook-review.md`, which is the user's direct `/dev review` request. It reviews and returns a result. It never edits the reviewed work, commits, posts, replies to or resolves threads, pushes or merges, and it starts no other reviewers. The caller applies fixes and does every service write. Its rules end when it returns the result.

## Step 1: Select the review mode and version

Identify the caller’s requested scope and choose one mode below. Establish its input and version identity before reviewing; do not count hosted triage as a new model pass.

| Mode | Input | Reviewed version |
|---|---|---|
| Change | worktree, base ref, committed changes | head SHA from the script's header line |
| Document | one draft file, committed or not | sha256 content digest from the header line |
| Hosted triage | findings the caller fetched (via `github`) with source URLs, and the PR head | the head SHA the findings were read on |

Hosted triage assesses findings another reviewer already made; it runs no model and never claims a cross-model pass happened. A change still needs change mode for a cross-model result.

## Step 2: Load the ledger and prepare the request

Read `references/cross-review-review-continuity.md` first: its ledger, related-instance search and convention rules apply in every mode. Then read the reference for the reviewer in play, which holds how the script runs it and its gotchas: `references/cross-review-codex.md` or `references/cross-review-claude.md` for change and document modes, `references/cross-review-coderabbit.md` for CodeRabbit findings in hosted triage mode and what a throttled CodeRabbit review means for a gate.

1. **Load the ledger** for this repository and branch, the same key before and after the PR exists (for a document, its path). Missing means a first pass.
2. **Write the prompt file** (change/document modes only) in scratch space: the caller's scope verbatim as OUT OF SCOPE / IN SCOPE (a Scope Brief when one exists), then "Report only blocking findings: correctness, security, data loss, or a scenario in `specs/` (a legacy `specs/stories.md` story, or a stated requirement when there is no change folder) the work doesn't meet. In change mode, for every scenario carrying a test token (`<capability>/<slug>#<key>` in a test name), confirm that the tagged tests' assertions establish that scenario's THEN, not merely that the test runs and passes: a token on a test that doesn't assert the outcome is a blocking finding. Rank them, give file and line, and say why each blocks. Give each its evidence: the file:line it rests on, the failure traced step by step, or a command you ran with its output. Report nothing else." Add the ledger text, including open findings and the evidence and fix SHAs behind earlier dispositions: a scratch-file path alone is not readable by every reviewer. For a document, add what decision it supports and what would change it.

## Step 3: Run the reviewer or enter hosted triage

For hosted triage, use the supplied findings and pinned head directly; skip prompt preparation and reviewer execution. For change/document mode:

**Run the reviewer** (change and document modes) as a long command, logging to scratch space. `<skill-dir>` is `dev`'s real directory:
   - change: `bash <skill-dir>/scripts/cross-review.sh <codex|claude> <worktree> <base-ref> <prompt-file> > <log> 2>&1`
   - document: `bash <skill-dir>/scripts/cross-review.sh <codex|claude> --document <file> <prompt-file> > <log> 2>&1`

   The last line is `STATUS=COMPLETED` or `STATUS=ERROR`; a log without one is still running. Never poll it and never put a timeout on it: a real review takes many minutes and prints nothing until it finishes. Wait the way the host does (`host-adapters.md`). In change mode, the script reviews committed changes only, so an uncommitted fix is never reviewed; it refuses a worktree with uncommitted or untracked files, since the reviewer would read them as part of the head SHA, and reports `STATUS=ERROR` if the worktree changes while it runs.

## Step 4: Triage and update dispositions

**Triage** each finding against the scope and reviewed version: the pinned head for change/hosted triage, or the reviewed snapshot for a document. An uncommitted fix or a later document edit is not evidence for that version. Blocking and in scope: open, for the caller to fix. Out of scope: recorded with the exclusion that covers it. Wrong premise or immaterial: rejected with evidence. Record each finding's evidence level, exactly one of `cited` (the file:line the finding rests on), `traced` (the failure followed step by step) or `ran` (a command and its output). Every finding records at least `cited`: the reviewer gives file and line, and triage locates a hosted finding's line. A finding whose line shows only where the alleged defect is, not what the finding asserts, or whose evidence otherwise doesn't show a premise it asserts (a cited line that doesn't show the bad input reaching it), rests on argument alone: the argument-only mark, not the level, records that the location isn't support. Before accepting such a finding for a fix pass, run the check that would settle it when the caller is already permitted to run it (a test, a grep, a validator), and record its result as the finding's evidence at level `ran`. A finding no permitted check can settle is triaged on its argument, keeps the level of the evidence it has, and is marked argument-only. Never reject a finding for lacking a run: document-mode findings and defects provable by reading stand at `cited` or `traced`. The Claude reviewer has no shell, so its strongest level is `traced`. Then run the related-instance search for each accepted defect. Record everything in the ledger.

## Step 5: Return the result and convergence state

**Return the result** (below). The caller fixes the open findings in one batch, commits them (for a change) or edits the draft (for a document), and asks again for the next pass, with the ledger.

**Convergence.** A pass converges when its triage and the ledger leave no unresolved blocker. A repeated settled finding without new evidence is recorded but doesn't block; a quiet pass never erases an earlier open finding. After fifteen passes with blockers left, return them for the user; don't start a sixteenth. Until then, a pass that leaves a blocker is followed by a fix batch and another pass: the limit is a ceiling for a review that isn't converging, not a target. The limit is per review round. A round runs from its first pass until it converges, and its fix batches stay inside it: a pass after a fix batch is the round's next pass, not a new round. A new round starts only after the previous one converged (a later delta review after re-evaluation or a hosted fix batch) or when the user authorizes one. The pass count lives in the ledger and carries across invocations: resuming a round continues its count, it doesn't restart it. Only the user can authorize another round after the limit; record that authorization in the ledger, and the new round gets up to fifteen passes of its own. A fix that changes reviewed behaviour needs review of the delta and whatever depends on it.

**Same-rule recurrence.** When two consecutive passes in a round find blockers in the same rule or mechanism, and the later one breaks the fix made for the earlier one, the next fix batch first asks whether that mechanism can be removed or narrowed to what the work can prove (an explicit input the caller passes, instead of a rule that infers it), and records the choice and its reason in the ledger. Another added case is still allowed when the ledger says why removing or narrowing won't do. This changes how a finding is fixed, never whether: the finding is still fixed, and the round still converges only with no blocker left.

**Unavailable.** On `STATUS=ERROR`, fix a setup error the script names and rerun; otherwise record the review as unavailable with its reason. A cross-model reviewer that can't run or is rate-limited is unmet coverage, never a pass, and a required review that is unmet blocks autonomous merge. A throttled CodeRabbit review is the one exception, and only as `references/cross-review-coderabbit.md` defines it.

## Result

Return exactly these five fields, plus the findings:

- **Reviewed:** the SHA (change, hosted triage) or `sha256:<digest>` (document), plus for a change the merge base from the script's `merge_base=` (`dev`'s completion reuses a review only on the same base).
- **Coverage:** reviewer, mode, passes run, and what was reviewed; or `unavailable: <reason>`.
- **Dispositions:** each finding's ID, disposition and evidence level (`cited`, `traced` or `ran`, with an argument-only mark where it applies), with evidence.
- **Unresolved blockers:** open in-scope blockers, or none.
- **Evidence:** the ledger location and the final pass’s log; for hosted triage, the supplied review/comment locations and an explicit statement that no new model pass ran.

A converged change review is summarized for the caller's record as `Cross-review: <reviewer>, <passes> pass(es), converged at <short-sha>`.

## Gotchas

Reviewer-specific gotchas live in that reviewer's reference.

- **A document's digest names a snapshot.** Edits made after the review started are not covered; review the new digest. Keep the review record (summary, reviewer, the converged digest) in the ledger and the caller's report, never in the reviewed file: writing it there changes the digest it names.
