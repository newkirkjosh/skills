# Cross-model review: feat-dev-cross-review

Reviewer: Codex (change mode, read-only). Round 1: 4 passes, converged at 3b20e1f (merge base 870dc4c). Round 2, a delta review after the hosted-review fixes: 15 passes to the per-round ceiling, each pass's finding fixed and re-evaluated by a fresh evaluator. Round 16, approved by the owner and scoped to the last open finding (F24): 3 passes, converged at 6272c31.

Final pass (round 16, pass 3): "No blocking F24 issue remains in the scoped delta. Step 2 no longer infers a change-review ledger from the PR head; it preserves earlier findings through an explicit handoff and requires the Result to disclose when they were not carried over."

| ID | Pass | Finding | Disposition |
|---|---|---|---|
| F1 | 1 | `/dev review` jumped to the shared procedure without resolving and pinning its inputs (a named change's worktree and base; a PR's hosted findings and head) | Fixed in e504e18; fresh evaluator PASS |
| F2 | 2 | Both `team` preflights named an unanchored runner path, which would be checked in the supervised repository | Fixed in c4892ac (resolved from the installed `dev` skill's real directory); fresh evaluator PASS |
| F3 | 2 | The runner's `git status` refreshes the index, a write outside `/dev review`'s scope | Fixed in c4892ac (`GIT_OPTIONAL_LOCKS=0`; runner unchanged); fresh evaluator PASS |
| F4 | 3 | Shared convention learning could edit a rules file during `/dev review` | Fixed in 4de4d74 (proposal recorded for the user instead); fresh evaluator PASS |
| F5 to F9 | 2: 1 to 5 | `/dev review` write targets: a relative or in-tree `TMPDIR`, the default temp directory, scratch prompt and log files, a reused log path, the ledger | Fixed one at a time (9abaf55, 07e5993, dd84f2c, 5b8c557, 8534358, 8ca826e): every target resolved with `realpath -m`, outside the reviewed tree, prompt and log new files in a fresh `mktemp -d` |
| F10 to F15 | 2: 6 to 9 | Document mode's reviewed tree and ledger location; a Git-directory ledger exception that was too broad; hard-linked ledger; ledger names that collided or exceeded the file-name limit | Fixed (f34356b, 080c263, 5034203, fdf12f5, 687925d, 08b10d6, 86e0cd3 and follow-ups): the repository's Git directories are part of the reviewed tree, the one exception is the exact default-form ledger path, a ledger must be a regular single-link file, keys are fixed-length digests |
| F16 to F23 | 2: 10 to 14 | Resuming another caller's ledger, the identity of a branch after its PR, remote and URL handling, symlinked drafts | Resolved by simplification: no resume lookup, no remote-derived identity; a draft path is resolved first; a user-named handoff path is accepted after the same checks |
| F24 to F26 | 2: 15, round 16: 1 to 2 | Hosted triage resuming an unrelated branch's ledger (push target, matching tip, unique tip each had a counterexample) | Fixed in fabe20a: hosted triage never resumes a change ledger by inference, keys `pr-` plus the head repository and ref, and accepts only a handoff path; the departure from the continuity reference's "same key" sentence is stated in the playbook |
