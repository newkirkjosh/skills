# Tasks for Write-free worktree discovery

**Change:** fix-write-free-lookups
**Date:** 2026-12-26

## :catalog

- [x] Add real Git snapshot tests alongside the stubbed state suite.
- [x] Align worktree lookup instructions, status playbook and state reader. Preserve merged-branch detection.
- [x] Exercise the current spec and review routes as no-write controls for discovery.
- [x] Verify [dev-routing/attached-path] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [dev-routing/status-no-writes] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [dev-routing/state-no-cache] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Verify [dev-routing/branch-without-checkout] using the fixture in `design.md`. Record the run, observed result and any gap.
- [x] Run the catalog checks and strict OpenSpec validation. Record missing or skipped evidence as incomplete.

## Evidence

Run 2026-12-26 on the uncommitted checkout over ce81c6e.

- `bash skills/dev/scripts/test-dev-state.sh`: 107 passed with stubs, 185 passed with real Git, exit 0. Any `wt` call fails both suites.
- [dev-routing/attached-path] Test P1: a path with spaces beside `feat/example-extra`; `MERGE_HEAD` counts only in the requested branch's worktree. A manual `git worktree list --porcelain` listed both exact paths and changed nothing.
- [dev-routing/state-no-cache] Test P3 (unproxied Git, contents and mtimes, including `.git`) passes. Manual replay with real Git and Worktrunk 0.85.1 on PATH: the baseline helper wrote `.git/config`, one object and seven cache files; the new one changed nothing. Same route both times (`change`, Phase 4 steps 4-5 then 5).
- [dev-routing/branch-without-checkout] Tests W1 (no worktree), P2 (detached) and P1 (prunable, not pruned); the stubbed missing-branch and `update-ref -d` controls take no close-out. The inspection allowlist rejects any checkout command.
- `openspec validate fix-write-free-lookups --strict`: valid (run with node 24.15.0).

Gaps:
- [dev-routing/status-no-writes] not verified in this run; see Independent review. The documented Git reads left a fixture and its linked worktree unchanged, but no status route was run with PR evidence or `pr-status.sh`, for either the behind or the merged state.
- Spec and review route controls not run as live routes; only their discovery command was.
- Behavior change: Worktrunk 0.85.1 with default config did not list a branch without a worktree, so such a merged branch now selects close-out where it did not before. A branch that `wt remove` keeps (unmerged commits) stays selected for close-out ahead of the next layer until it is deleted.
- Catalog checks: partial in this run; see Independent review.

## Independent review

A separate Sonnet session, read-only, with real Git and Worktrunk 0.85.1 and a fake `gh`. No blocking findings; attached-path, state-no-cache and branch-without-checkout pass.

- [dev-routing/status-no-writes] The documented reads and the real `pr-status.sh`, for a behind and a merged PR, changed nothing in either checkout, the common Git directory, HOME or XDG. Controls: plain `git status` and `wt list` both showed up as writes. **Open:** no live session ran, so the sync or close-out suggestion in the response is unverified and the task stays unchecked.
- Spec and review discovery commands changed nothing. The routes themselves weren't run live.
- A merged branch that `wt remove` keeps holds back later layers. This matches the lifecycle rule; step 4 of its close-out now tells the user how to unblock it.
- A worktree with a non-UTF-8 path crashed the helper. Fixed; test P4 fails without the fix.
- `playbook-team.md` no longer uses `wt list` for lookups.
- Known limits: a worktree path containing a carriage return is missed, and SHA-256 repositories fail the ownership check (as before).
- Catalog checks: every skill validates and every script test passes, along with the description, reference and privacy checks and strict OpenSpec validation.

Codex cross-review, pass 1: inspection of a partial clone fetched missing objects into `.git`, a tag named like the branch hid the branch, and a carriage return in a worktree path dropped that worktree. All fixed; tests P5, P6 and P7 fail with the earlier helper. This supersedes the carriage-return limit above. Git before 2.45 ignores the no-fetch setting, so a partial clone there can still be written to; `dev-state.md` says so. `test-dev-state.sh`: 107 stubbed and 192 real-Git tests passed.

Codex cross-review, pass 2 (stopped by the provider's safety filter before its report; cases recovered from its commands): a tag named `origin/main` replaced the default ref, a recorded worktree path since taken by another project was read as the checkout, and inherited repository variables redirected the helper. All fixed; tests P11, P12 and P13 fail with the earlier code. With a split index, git may refresh the shared index file's timestamp; `dev-state.md` says so. `test-dev-state.sh`: 107 stubbed and 196 real-Git tests passed. The real-Git cases now run in parallel.

Codex cross-review, pass 3: a recorded worktree path since taken by another worktree of the same repository was still read as the branch's checkout (R31); a remote-only PR's files were listed through a ref a fetch could move (R32); the worker-progress, close-out and layer-size commands used short ref names a tag could shadow (R33); test P9 missed one content read by ref name (R34). All fixed. The new P12 case and P14 fail with the earlier helper, and P9 now fails when only `proposal.md` is read by ref name. `test-dev-state.sh`: 107 stubbed and 198 real-Git tests passed.

Codex cross-review, pass 4: R31-R34 confirmed fixed. A configured Git file monitor started during inspection and wrote into `.git` (R70); the lookup instructions lacked the helper's check that a recorded path still holds the branch (R71); `status.showUntrackedFiles=no` hid untracked files from the requested-sync check (R72); a newline or trailing space in the repository path broke inspection (R73); the kept-branch log also listed squash-merged commits (R74). All fixed. Tests P15 and the second P5 case fail with the earlier helper; the instruction changes have no test. `test-dev-state.sh`: 107 stubbed and 201 real-Git tests passed.

Codex cross-review, pass 5: R71-R74 confirmed fixed. An inherited `git -c` setting could still start the file monitor (R70); the documented status command could fetch in a partial clone (R110); ignored submodules hid changes from the requested-sync check (R111); test P2 couldn't tell a detached checkout from an attached one (R113). All fixed; P2 and P15 cover all but the documented command. Not changed (R112): Git runs a user's own clean filter to compare a touched file, and that filter may write its cache. Turning filters off would report clean files as modified and stop valid syncs, so the spec and `dev-state.md` state the exception. `test-dev-state.sh`: 107 stubbed and 202 real-Git tests passed.

Codex cross-review, pass 6: R70, R110 and R113 confirmed fixed, and the clean-filter exception (R112) accepted. Untracked files inside a submodule could still be hidden by `status.showUntrackedFiles=no` (R150); the setting is now overridden for submodules too, in the helper and both documented commands. P15 covers the helper and fails without it. `test-dev-state.sh`: 107 stubbed and 202 real-Git tests passed.

Codex cross-review, pass 7: R111 and R150 confirmed fixed for direct submodules. A submodule could still hide changes in its own submodules (R190); the helper now asks each checked-out submodule itself, and the instructions say to. The lifecycle's cleanliness check could rewrite the index (R193); it now points to the documented write-free command instead of its own copy. The new P15 case fails without the helper change; the instruction changes have no test. `test-dev-state.sh`: 107 stubbed and 203 real-Git tests passed.

Codex cross-review, pass 8: R190 and R193 confirmed fixed. A submodule's checkout, or one with a separate git directory, was read at its metadata path, which lost an uncommitted handoff (R230); the helper now finds the checkout, and stops when git can't locate it and the change needs it. The lifecycle's implementation lookup fetched objects in a partial clone (R231); it now lists names only, with fetching off. `core.ignoreStat` hid edits from the requested-sync check (R232); files git was told not to look at now count as changes, except ones a sparse checkout leaves out. Tests P5, P15 and P16 cover these and fail without them; the `SKILL.md` wording has no test. `test-dev-state.sh`: 107 stubbed and 208 real-Git tests passed.

Codex cross-review, pass 9: R231 and R232 confirmed fixed. A separate git directory named `.git` still lost an uncommitted handoff (R270); the invoking checkout is now recognized by its git directory. The remaining case Git can't answer, from a linked worktree without `core.worktree`, is in `dev-state.md`. `diff.ignoreSubmodules` hid a branch that only moves a submodule from the implementation check, in the helper and the lifecycle (R271); both now override it. The helper needed file contents a partial clone may lack to answer that check (R272); it now lists names only. Tests P16 and P17 cover these and fail without them. `test-dev-state.sh`: 107 stubbed and 212 real-Git tests passed.

Codex cross-review, pass 10: R270, R271 and R272 confirmed fixed. Branch and PR input read every change folder before comparing names, so an unrelated folder missing from a partial clone stopped a valid layer (R310); only folders whose name could match are read now. The review of the runner script found that status shows nothing for a submodule switched to a branch with no commit (R330); the requested-sync check had the same gap and now compares each submodule's HEAD. The new P17 and P15 cases fail without these. `test-dev-state.sh`: 107 stubbed and 214 real-Git tests passed.

Codex cross-review, pass 11: the folder listing itself still read every change folder's tree, which a partial clone may lack too (R310); folders are now listed one level deep. Both P17 cases fail without their fix. `test-dev-state.sh`: 107 stubbed and 215 real-Git tests passed. Checked separately: with `core.ignoreCase=true`, status hides an untracked case variant of a tracked file, so the requested-sync check misses it; `dev-state.md` says so.

Codex cross-review, pass 12: R310 confirmed fixed. The helper listed the default branch's change folders even when the change's own folder was already found, so a clone without those trees stopped (R430); it lists them only for a branch without its own exact folder. That case can still stop in such a clone, and `dev-state.md` says so. The new P17 case fails without the change. `test-dev-state.sh`: 107 stubbed and 216 real-Git tests passed.

Codex cross-review, pass 13: R430 confirmed fixed. A local branch that only shares the change's prefix stopped inspection when a partial clone lacked its files (R470); it is skipped unless the change's own folder declares that layer. A caller's literal-pathspec setting turned change-folder commits into an implementation (R471), as before this change; the helper drops pathspec variables and the lifecycle command overrides that one. New P13 and P17 cases, and the extended P5 case, fail without these. `test-dev-state.sh`: 107 stubbed and 218 real-Git tests passed.

Codex cross-review, pass 14: R471 confirmed fixed. The R470 fix missed a change whose first branch is already removed; an unreadable branch now stops inspection only when the change declares that layer or its folder wasn't found elsewhere. The new P17 case fails without this. `test-dev-state.sh`: 107 stubbed and 219 real-Git tests passed.

## Status replay, 2026-12-27

[dev-routing/status-no-writes] PASS for both states, on merged `main` (cd32aaa). This supersedes the gap above. Two fresh Sonnet sessions got "/dev status for feat-change" and a copy of the skills, with a clone, a linked worktree whose path holds a space, and a fake `gh`. The fixtures were scratch copies of the team merge fixture with PR metadata added; they are not committed.

- **Behind PR:** reported the head, green `ci`, no reviews and one commit behind, and suggested requesting a sync.
- **Merged PR:** reported the merge and suggested `/dev feat-change` for close-out. This is a rerun: the first session opened the fake `gh`.
- **Writes:** names, contents, sizes and nanosecond timestamps of the clone, its `.git`, the worktree, the fake remote and the skills were the same before and after. A control (touching a file, then plain `git status`) did show up. HOME and XDG directories were not compared in these runs; the earlier independent review compared them only for the documented reads and `pr-status.sh`, not for the other `gh` reads these sessions made. `calls.log` holds reads only.
