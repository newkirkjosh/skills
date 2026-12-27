# Write-free worktree discovery

## Evidence at [the baseline](https://github.com/newkirkjosh/skills/commit/ce81c6e26fb8f16cc3e3278f3dc0d97e0200c07c)

In a fresh fixture, `git worktree list --porcelain` changed no observed file. Worktrunk 0.85.1 listing wrote Git configuration, an object and seven cache files. The state helper also created seven cache files with real Worktrunk.

Use `Fixture` in `skills/dev/scripts/test-dev-state-real.py`, call `implementation()` and use an isolated HOME and XDG config. Compare relative file names and nanosecond modification times under the entire repository including .git before and after each command. Both commands exited 0. The second command was `wt list --format=json`.

In a fresh fixture call `implementation()` and `pr()`, keep the fixture gh stub but use real Git and Worktrunk on PATH. Invoke `bash dev-state.sh feat-example` from the fixture with its JSON state. It returned the change playbook and Phase 4 steps 4–5, then Phase 5, exit 0. The new files were under `.git/wt/cache/`. The normal fixture substitutes wt, masking this effect.

`skills/dev/SKILL.md` Worktrees and Status reads, `references/playbook-status.md`, `references/playbook-change.md` and lifecycle lookup wording still direct callers to Worktrunk. Review and spec already use Git for discovery. `dev-state.py` uses Worktrunk for both checkout paths and branch membership in merged close-out.

## Proposed change

The helper is an extension of the original issue. `skills/dev/references/dev-state.md` explicitly allows cache and default-branch writes today. Update that documented exception alongside the helper if this scope is accepted. The two worktree lookup instructions can be corrected independently.

Read worktree records directly with Git, matching the full branch ref and preserving paths with spaces. Use local refs independently for branch-only evidence. Audit lifecycle path reads separately from richer status operations. Preserve PR evidence, stale hints and sync guards. A missing or prunable checkout cannot authorize creation in a read-only route.

## Verification plan

- [dev-routing/attached-path] Compare the chosen path with the fixture’s known path and inspect before and after snapshots including the common directory.
- [dev-routing/status-no-writes] Replay both states with fake remote reads, record tool calls and compare the checkout and common directory. Reject cache writes even on a correct response.
- [dev-routing/state-no-cache] Repeat the real-tool replay above with fresh Git state and compare paths, contents and modification times.
- [dev-routing/branch-without-checkout] Test detached and prunable entries alongside the branch-only case. Compare against a missing branch control and check no checkout command ran.
