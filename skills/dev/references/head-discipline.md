# Head Discipline

Adapted from fx/skills `dev/references/head-discipline.md` (MIT, see `../LICENSE.txt`).

When to push, what a review or CI result is evidence of, and what order to wait in. `dev` applies these rules (Phase 4 in `lifecycle.md` and `completion.md`); change them here, not at the point of use.

One failure motivates all of it: **every push invalidates the evidence gathered for the commit before it.** A workflow that pushes between collecting evidence and using it pays for the same wait twice. Upstream measured a long unattended run spending about 70% of its wall clock waiting on CI, most of it on runs a later push had already made stale.

## The candidate head

The candidate head is the commit you intend to merge. Everything that can still change the tree happens before it exists; everything slow and head-scoped happens after.

1. Implement, and commit everything the change needs: code, tests, tracker docs, generated files, the archive move. A "finalizing" commit after review is a push you didn't need.
2. Run every local check and the local review (the cross-model review, converged). Batch every finding and fix them in one pass.
3. Run any verification that doesn't need a PR (the app, the test plan).
4. Push once. Record that SHA as the candidate head.
5. Open or update the PR. Hosted reviewers (CodeRabbit and the like) start on the push.
6. When they report, settle every finding in one round using the pull-request reference in `github`. A fix push makes a new candidate head: go back to step 5 for the delta and what it affects (§ Evidence is SHA-scoped).
7. Once hosted review has nothing blocking, wait for CI on the current candidate head.
8. Check the merge gates against that same SHA, then hand off merge-ready. No other `dev` playbook merges: the user does, or asks for it, always with `--match-head-commit <sha>`, or `team` (the skill or the playbook) merges after its own check through its merge gate's SHA-guarded REST call (`sha=<sha>`), never `gh pr merge`.

**Every push after step 4 re-enters at step 5**, whatever produced it: a review fix, a CI fix, a forgotten doc. Jumping from a CI fix straight to another CI wait ships a commit no reviewer has read.

**Nothing between step 7 and the merge may push**, the hand-off included. A gate that needs a commit is a defect in an earlier step; if one slips through, it is a push like any other.

CI starts by itself on every push, and that's fine; it may be green by step 7. The rule is not "stop CI from running" but "don't spend a turn watching a run you are about to invalidate."

## Evidence is SHA-scoped

Every review result and every CI result is about exactly one commit. Note the SHA next to it; a result with no SHA is not evidence.

When the head changes:

- Waits for the old SHA are superseded. Stop them; never read their verdict, pass or fail, as the new head's.
- Review results for the old SHA still hold only for code the delta can't affect. Re-review the delta plus whatever depends on it: callers of a changed function or interface, consumers of a changed config, dependency or generated file. When you can't tell what it affects, re-review the whole change. CodeRabbit re-reviews every push on its own; a reviewer that doesn't must be re-run explicitly, or the new commits ship unreviewed by it.
- A verdict whose SHA you can't confirm is not a pass.

## Batch findings: one fix pass per push

Collect, classify, deduplicate, fix once, push once. Never `finding → fix → push`, then the next finding: each push restarts CI and every push-triggered reviewer, so N serial fixes cost N cycles.

Take everything already reported (local reviewers, hosted reviewers, verification, known CI failures for this head) into the batch. Don't hold the batch open for a reviewer that hasn't reported; its findings are the next batch, against the new head.

## Wait order

1. Never start or wait on hosted review for a head you already know must change. Fix and push first.
2. Wait on hosted reviewers before CI: their findings decide whether the head survives at all.
3. Wait on CI last, once the head has no unresolved blocking finding.

Read `pr-evidence.md` in the `github` skill's references directory for the single evidence contract and status/wait helper paths. Resolve `dev`’s real skill directory, then `../github`; paths never depend on the project working directory. An absent reviewer report is unknown. Only positive repository/service authority can establish an optional reviewer as not configured; record that authority.
