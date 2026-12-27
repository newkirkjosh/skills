# File evidence in committed changes

## Evidence at [the baseline](https://github.com/newkirkjosh/skills/commit/ce81c6e26fb8f16cc3e3278f3dc0d97e0200c07c)

With identical tasks, the real Git fixture routed a directory named `proposal.md` exactly like a proposal file. Omitting the path chose a different step.

Use `Fixture` from `skills/dev/scripts/test-dev-state-real.py` in three fresh temporary directories. Call `branch("feat/example")`, then write `openspec/changes/feat-example/tasks.md` with a catalog layer and one unchecked task. Leave the proposal absent, write `proposal.md/child`, or write `proposal.md`. Commit, check out main, set the fixture branch to main, leave worktrees empty and call `outcome` on `dev-state.sh` with `["feat/example"]`. All exited 0.

| Proposal | Playbook | Step |
| --- | --- | --- |
| Absent | unresolved | Reconstruct change folder |
| Tree | change | Reconstruct Scope Brief |
| Blob | change | Reconstruct Scope Brief |

In `dev-state.py`, `load_folder` tests local files with `is_file()` but accepts successful `git show` output for refs, including tree listings. The inherited comparison also reads with `show`. Design presence has a separate exact-path check.

## Proposed change

Check object type at the same ref and path before consuming committed text, including inherited comparisons. Treat trees as absent. Preserve the existing unavailable-evidence path for command failures. Keep the existing exact design check unless regression tests expose a difference.

## Verification plan

- [dev-state/proposal-tree] Repeat the three-way replay above in both the fake and real Git suites. Assert the exact playbook and step.
- [dev-state/proposal-blob] Keep the blob control in the same test so ignoring all proposals fails.
- [dev-state/inherited-tree] Compare a base and child ref with different child names against a pair with no proposal. Check identical ownership outcomes and unchanged refs.
- [dev-state/archived-tree] Repeat the absent and tree controls under the archive prefix and compare the complete route.
