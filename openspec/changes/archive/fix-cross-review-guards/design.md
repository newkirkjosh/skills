# Review isolation and final status

## Evidence at [the baseline](https://github.com/newkirkjosh/skills/commit/ce81c6e26fb8f16cc3e3278f3dc0d97e0200c07c)

A failed final Git status returned `STATUS=COMPLETED` and exit 0. A simulated reviewer write reached disk before the runner detected it. Actual hook execution remains unverified.

Use a clean disposable branch one commit ahead of main and a nonempty prompt outside the checkout. Run `bash skills/dev/scripts/cross-review.sh claude <checkout> main <prompt>` with PATH stubs. A reviewer stub sets an external flag and exits 0. A Git wrapper delegates to real Git except for status after the flag, when it prints a diagnostic on stderr and exits 128 with empty stdout. The clean control and failing probe both printed `REVIEWER_EXIT=0` and `STATUS=COMPLETED`. The initial status checks command success. The closing test only checks stdout.

With normal Git and a reviewer stub creating an untracked marker, exit was 1 with `STATUS=ERROR`, but the marker remained. This tests detection, not actual host hooks. The Claude options restrict tools and MCP servers. A controlled hook test is needed to establish host behavior.

`git ls-files '*cross-review.sh'` returned only the runner and its test in `skills/dev/scripts/`. The issue predates retirement of the second copy.

## Proposed change

Separate the final command result from its output. Require both a successful check and a clean tree. Before selecting hook controls, test a harmless local hook in an isolated fixture with a positive control. Where isolation cannot be established, stop before starting a hook-capable review. Keep the owner merge boundary for the runner and tests.

## Verification plan

- [cross-review/status-unavailable] Stub only final status. Assert stderr, exit and last line for both change reviewer selections.
- [cross-review/hook-isolation] Run user and project hook fixtures separately, in change and document modes. Prove the unguarded fixture writes in a disposable control, monitor writes during guarded runs and compare snapshots. A stub alone leaves host behavior unverified.
- [cross-review/dirty-review] Inject each mutation separately on a disposable branch and check the diagnostic.
- [cross-review/clean-review] Run the control without fault injection and assert both status calls occurred.

## Known limits

- Under `core.ignoreCase=true`, an empty linked worktree in an ignored directory whose name matches a submodule's apart from case goes unnoticed when the repository behind it can't be read (R450 in `evidence.md`). It holds only a `.git` file, so no reviewed content changes. The owner accepted this; Codex rated it blocking.
- Codex cloud-managed requirements, and Claude policy from MDM, the registry or a first fetch at launch, are not checked.
