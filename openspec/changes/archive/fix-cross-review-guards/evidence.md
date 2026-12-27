# Evidence for Review isolation and final status

**Date:** 2026-12-26 · Claude Code 2.1.358, codex-cli 0.180.0, Linux

## Controls selected

| Reviewer | Per-run control | Fail-closed |
|---|---|---|
| Claude | `--settings '{"disableAllHooks":true}'` | Refuses managed or cached server-managed settings that declare `hooks` or `enabledPlugins`, or can't be parsed |
| Codex | `-c features.hooks=false -c notify=[]` | Refuses unless `features list` has one `hooks` row reading `false`; refuses `/etc/codex` policy files that mention `hooks` or `notify` |

`--safe-mode`, `--restricted` and `--bare` were not used: per local `claude --help` they also drop `CLAUDE.md`, user settings or OAuth.

## Method

Real installed CLIs in `unshare -rn` (no external network), empty `HOME`, `CLAUDE_CONFIG_DIR` and `CODEX_HOME`, dummy API key. Codex completed turns against a loopback fake Responses server. No model was called. Codex hook trust was simulated with `--dangerously-bypass-hook-trust`, in fixtures only.

## [cross-review/hook-isolation]

Direct CLI controls, unguarded then guarded:

- Claude: user, project and local `SessionStart`, `UserPromptSubmit`, `Stop`, `SessionEnd` fired unguarded; none guarded. A `--plugin-dir` hook fired unguarded; not guarded. Project, local and user `disableAllHooks:false` did not override the guard. `Stop` here follows an API failure.
- Codex `exec`: user and project `SessionStart`, `UserPromptSubmit`, `Stop` and `notify` fired unguarded; none guarded. Project `features.hooks = true` did not override the guard (turn not completed in that probe).
- Codex `review`: user and project `UserPromptSubmit` and `notify` fired unguarded; none guarded.

The runner itself, baseline (`ce81c6e`) against patched, markers written into or beside the fixture checkout:

| Path | Baseline markers | Patched |
|---|---|---|
| claude change | user, project, local | none |
| claude document | user | none |
| codex change | user, project prompt; notify | none |
| codex document | user; notify | none |

Markers are persistent files, so a hook that ran during the review would still show after it.

## [cross-review/status-unavailable], [cross-review/dirty-review], [cross-review/clean-review]

`bash skills/dev/scripts/test-cross-review.sh`: 131 passed, 0 failed (stubs). The same tests against the baseline runner: 115 passed, 16 failed, including both failed-final-status cases. Moved HEAD and edited or untracked files end in `STATUS=ERROR`; the clean control makes both status calls.

## Gaps

- Managed hooks were not exercised against a real CLI: no managed directory exists on the test host and `/etc` was not written. The refusal is tested with stubs through `CROSS_REVIEW_EXTRA_MANAGED_DIR`.
- Not checked: macOS MDM or Windows registry policy, Codex cloud-managed requirements, and Claude server-managed settings fetched for the first time during the launch. The `remote-settings.json` format is assumed to be plain settings JSON.
- Claude plugin hooks were tested with `--plugin-dir`, not a marketplace install. Codex plugin hooks were not tested; the runner disables every enabled plugin.
- Real Claude runs never completed a turn (dead endpoint), so tool-event hooks were not reached.
- Other command-running settings (Claude `apiKeyHelper`, `env`; Git `core.fsmonitor`) are not hooks and are out of scope.

## Independent review

A separate read-only Sonnet session reran the regression tests (131 passed; 115 passed and 16 failed against the baseline runner) and repeated the real-CLI hook runs with its own fixtures. User, project and local hooks fired on the baseline and not on the patched runner. No blocking findings. It couldn't reproduce the Claude `Stop` control; its Claude turns never completed.

## Codex cross-review, pass 1

Codex found gaps in the first version. All were confirmed and fixed; each new test fails with the earlier code put back.

| Gap | Now |
|---|---|
| `git status` exits 0 but skips an unreadable directory | Any warning from the check is a failure |
| `ignore = all` submodules and `assume-unchanged` files hide edits | Overridden; index flags that hide edits refuse the review |
| The final HEAD read printed the SHA but failed | `STATUS=ERROR` |
| An escaped TOML key (`"n\u006ftify"`) passed the text search | The policy is parsed; one that can't be parsed refuses |
| An inherited `noglob` hid Claude's managed drop-in files | Listed with `find` |
| Apps-row tests passed only because the hooks row was missing | Fixtures carry a valid hooks row |

`test-cross-review.sh`: 145 passed. This supersedes the earlier count and the `/etc/codex` "mention" rule: a comment no longer refuses. Ignored files are still not compared. A sparse checkout that leaves files out is refused. The real-CLI hook runs were not repeated; the launch arguments are unchanged.

## Codex cross-review, pass 2 (stopped early)

The provider's safety filter ended the run before a report. These cases were taken from its commands and reproduced:

- Flags on a submodule's own entry, or inside an inactive submodule, still hid edits. Each checked-out submodule is now checked on its own.
- An inherited `GIT_DIR` made the runner review another repository. Inherited repository variables are now dropped.

`test-cross-review.sh`: 150 passed. The inactive-submodule and `GIT_DIR` tests fail with the pass 1 behavior put back.

## Codex cross-review, pass 3

| Finding | Now |
|---|---|
| R50: files in a submodule that isn't checked out, or one made unreadable, were missed | It must be an empty, readable directory |
| R51: a policy directory that can't be searched read as "no policy" | Refused; only a path known not to exist is skipped |
| R52: a clean submodule with an accented name was refused | Paths are read NUL-delimited |
| R53: evidence overstated the sparse-checkout refusal | Wording fixed above |
| R54: ignored submodules and skip-worktree had no test that depended on them | Both added |
| R55: tests accepted a Codex override without its `-c` | Tests check the pair |

Also found while fixing these: given a subdirectory of the worktree, the flag check covered only that subdirectory. It now starts at the root.

`test-cross-review.sh`: 168 passed. Undoing each guard separately (policy directory, unchecked submodule, ignore overrides, both index flags, submodule recursion, checkout root, path quoting, and the `-c` before the hooks, notify and sandbox overrides) made at least one test fail every time.

## Codex cross-review, pass 4

R50-R55 confirmed fixed. New findings, all fixed:

| Finding | Now |
|---|---|
| R60: `core.trustctime=false` or `core.checkStat=minimal` hid a same-size edit that kept its timestamp | Both overridden. Git compares change times in whole seconds, so such an edit within one second of the first check is still missed |
| R61: a branch that only moves an ignored submodule was "nothing to review" (older than this change) | The range check, Claude's diff and Codex's command all show it |
| R62: a silent `find` failure read as an empty submodule | Its exit status is checked; no test |
| R63: three protections had no test | Submodule listing failure, untracked-file mode and file watcher each have one |
| R64: the reference pages didn't say which managed policies are checked | Stated |

`test-cross-review.sh`: 177 passed. Undoing each tested protection separately made its test fail.

## Codex cross-review, pass 5

R50-R64 confirmed fixed. New findings, all fixed:

| Finding | Now |
|---|---|
| R90, R92: `core.ignoreCase=true` hid a new file differing only in case; `core.fileMode=false` hid an executable-bit change | Checked past when the checkout is clean without it (the case part was reworked in pass 6). A checkout that needs the setting is still reviewed, and there such a change is still missed |
| R91: `diff.relative=true` cut the review down to the given subdirectory | The range check, Claude's diff and Codex's command override `diff.relative`, `diff.external`, textconv filters and ignored submodules; other diff settings, such as `diff.noprefix`, still apply |
| R93: no test read the diff Claude received, so the pass 4 claim that undoing each protection failed a test didn't hold for that diff | Tests now read it |
| R94: a failed final check replaced the reviewer's own exit status | Kept |

`test-cross-review.sh`: 186 passed.

## Codex cross-review, pass 6

R90-R94 confirmed fixed. New findings, all fixed:

| Finding | Now |
|---|---|
| R130: the pass 5 override of `core.ignoreCase` also changed which files are ignored | The user's setting decides what is ignored; case variants of tracked files are looked for separately |
| R131: `core.symlinks=false` hid a symlink turned into a regular file | Checked like `core.fileMode` |
| R132: no test for the textconv override | Added |
| R133: with a guard removed, the empty `.git` test recursed without end | A directory that isn't the root of its own checkout stops the check |
| R134: evidence claimed all diff settings are overridden | Corrected above |

`test-cross-review.sh`: 191 passed.

## Codex cross-review, pass 7

R131-R134 confirmed fixed; R130 was incomplete. New findings, all fixed:

| Finding | Now |
|---|---|
| R170: a case variant of a tracked file was missed when only the user's case-insensitive rules un-ignore it | Every untracked file is listed; only the user's rules decide what is ignored |
| R171: a failed `check-ignore` still completed | Its exit status is checked |
| R172: a git failure while testing a stricter setting turned that check off | The review is refused |
| R173: the case check hid a missing untracked-mode override from the tests | It runs only under `core.ignoreCase=true`, so the untracked test depends on the override again |
| R174: no test reached the checkout-root guard | Added, with a time limit |

`test-cross-review.sh`: 196 passed.

## Codex cross-review, pass 8

R171-R174 confirmed fixed. The case check was still incomplete (R90, R130, R170), so it was replaced: it now looks only for an untracked file whose name equals a tracked one apart from ASCII case, which is what git hides. It no longer asks which files are ignored, so an ignored case variant of a tracked file is an error too.

| Finding | Now |
|---|---|
| R210: ignored names such as `:memory:` or `[id].tsx` turned the case check off | No name is passed to git as a pattern |
| R211: two listings could cancel out an edit, or fail when a build added a file between them | Untracked files are listed once |
| R212: inherited pathspec settings refused a clean review | No pathspecs are used |
| R213: no test changed the reviewed snapshot | Added, for a passing and a failing reviewer |

`test-cross-review.sh`: 200 passed. R211 has no test of its own.

## Codex cross-review, pass 9

A usage limit interrupted the run. These cases were taken from its commands and reproduced as tests before it resumed. All are under `core.ignoreCase=true`:

| Case | Now |
|---|---|
| A case variant present before the review turned the case check off for the whole run | Refuses, except on a case-insensitive filesystem, where the checkout may need the setting |
| Thousands of case variants broke the pipe that shortens the message, so none was reported | The whole list is compared first, then shortened |
| An ignored case variant directory that can't be read gave only a warning | Any warning while listing is an error |
| A repository inside a case variant of a tracked directory is listed only as a directory | Its files are listed and compared too |

`test-cross-review.sh`: 208 passed. Undoing each change fails a test. The case-insensitive filesystem is simulated with a `.GIT` file, not a real mount.

The resumed run reviewed those fixes. All prior findings were confirmed fixed. New findings:

| Finding | Now |
|---|---|
| R250: an ignored repository in a case variant of a tracked directory refused the review even when no file names matched | Its files are compared instead (completed in pass 10) |
| R251: a separate file named `.GIT` read as a case-insensitive filesystem | `.GIT` has to be the same file as `.git` |
| R252: no test covered a strict check that can't run | Added |
| R253: managed Claude settings that are a pipe hung the run | Anything but a regular file refuses |

`test-cross-review.sh`: 212 passed. Undoing each change fails its test. The case-insensitive filesystem is simulated with a `.GIT` link.

## Codex cross-review, pass 10

R251-R253 confirmed fixed. New findings:

| Finding | Now |
|---|---|
| R290 (with R250): a directory in an ignored repository still matched a tracked file's name | Directories never match a file; a repository matches only a submodule's name |
| R291: a caller's `CDPATH` could send a relative worktree path to another checkout, as before this change | `CDPATH` is dropped |
| R292: no test required exactly one hooks row | Added, with two rows that disagree |

`test-cross-review.sh`: 216 passed. Undoing each change fails its test.

## Codex cross-review, pass 11

R290 and R291 confirmed fixed. New findings:

| Finding | Now |
|---|---|
| R330: a submodule switched to a branch with no commit lost its files, and Git's status showed nothing | Each checked-out submodule's HEAD must be the recorded commit |
| R331: a case variant of a submodule was missed inside another ignored repository | Repositories found there are compared with submodules too |
| R292: two hooks rows that both read false were refused but not tested | Added |
| R332: the test's stated prerequisites left out Python 3.11 and `timeout` | Added |

`test-cross-review.sh`: 221 passed. Undoing R292, R330 or R331 fails its test; R332 is a comment.

## Codex cross-review, pass 12

R292 and R330-R332 confirmed fixed. New findings:

| Finding | Now |
|---|---|
| R370: a bare repository in a case variant of a submodule was missed. So was any plain directory there, which Git's status hides even when it isn't ignored | No directory with a file in it may take a submodule's name in another case |
| R371: a submodule HEAD read that printed the commit but failed was accepted | The read has to succeed |
| R372: the pass 11 note claimed a test for a comment change | Corrected |

`test-cross-review.sh`: 226 passed. Undoing R370 or R371 fails its tests.

## Codex cross-review, pass 13

R371 (for the final check) and R372 confirmed fixed. New findings:

| Finding | Now |
|---|---|
| R390: an empty directory in a case variant of a submodule isn't refused | Not changed. Git records no empty directory under any name, so nothing in the checkout differs from HEAD. The pass 12 wording said "no directory" and is corrected |
| R391: a submodule HEAD read that failed during a strict-settings check dropped that check | A failed read is an error; only a different commit counts as a change |
| R392: no test covered a submodule entry that is only flagged | Added |

`test-cross-review.sh`: 229 passed. Undoing R391 fails its test, and so does dropping the flag check for submodules.

## Codex cross-review, pass 14

R390 accepted as declined and R392 confirmed fixed. Findings:

| Finding | Now |
|---|---|
| R391: Git also exits 1 for a submodule branch it can't read, so the pass 13 fix still dropped a strict check | Any failed read is an error |
| R410: a repository below a case variant of a submodule was missed | Every untracked repository's path is compared, with the directories above it |
| R411: no test failed without the overrides that make status report ignored submodules | Added |

`test-cross-review.sh`: 234 passed. Undoing each change, or both overrides, fails its test.

## Codex cross-review, pass 15 (the last under the 15-pass cap): not converged

R391, R410 and R411 confirmed fixed. Findings:

| Finding | Status |
|---|---|
| R450 (blocking): under `core.ignoreCase=true`, an empty linked worktree in a case variant of a submodule is missed when the repository behind it can't be read | Accepted by the owner as a known limit (`design.md`), not fixed. The directory holds only a `.git` file, so no reviewed content differs from HEAD, as with R390. Codex hasn't answered this |
| R451: the test for a submodule's case variant inside another repository passed without the code it covers | The fixture is now an empty repository |

`test-cross-review.sh`: 234 passed. Undoing the code R451 names now fails its test. That test change has had no Codex review.
