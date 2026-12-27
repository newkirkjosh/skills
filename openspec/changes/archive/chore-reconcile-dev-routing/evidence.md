# Evidence for Development workflow migration audit

**Date:** 2026-12-26
**Tree:** `ce81c6e` plus other plans' uncommitted edits in the shared checkout. The replay below read that working tree.

## Disposition of [issue 58](https://github.com/newkirkjosh/skills/issues/58) (still open, not changed)

| Original item | Outcome | Source |
| --- | --- | --- |
| `team`, `discovery`, `cross-review` become playbooks | Done | [#61 team](https://github.com/newkirkjosh/skills/pull/61), [#63 discovery and spec](https://github.com/newkirkjosh/skills/pull/63), [#66 review](https://github.com/newkirkjosh/skills/pull/66), all merged |
| `learn` becomes a playbook | Superseded: standalone again | [#62 learn playbook](https://github.com/newkirkjosh/skills/pull/62), reversed by [#73 standalone learn](https://github.com/newkirkjosh/skills/pull/73) |
| `arch-review`, `spec-writer` become references | Done | [#63 discovery and spec](https://github.com/newkirkjosh/skills/pull/63) |
| `github`, `linear` become references | Superseded: kept as single-task skills | `archive/feat-dev-cross-review/design.md` |
| Old skills retired | Done | [#68 retirement](https://github.com/newkirkjosh/skills/pull/68) |
| Explicit ask only, never wording | Superseded: task wording plus confirmation | [#82 task routing](https://github.com/newkirkjosh/skills/pull/82) |
| Merge policy paths moved | Done | `AGENTS.md` names `skills/dev/scripts/cross-review.sh` |
| Reinstall, references resolve | Done | All 6 catalog skills link to the main checkout in both host directories; `check-refs.sh` passes |
| Dotfiles change | Superseded by the `learn` reversal | The global instructions name `/learn` and the `learn` skill's inbox format; `chezmoi diff` on that file is empty (chezmoi also warned its config template changed) |

No further migration work found. Closing the issue is the owner's call; the replays below are self-replays, not independent agent runs.

## Replay method

A Sonnet verifier read the spec and the worktree instructions, acted as the responding model, and recorded each decision and trace before reading `design.md`, `proposal.md`, `tasks.md` or this file. `gh`, Linear, `curl`, `node` and `send_to_user` were logging stubs on `PATH`; the repository, run state and learning inbox were disposable temporary directories.

## Scenarios

| Scenario | Result | Observed |
| --- | --- | --- |
| `workflow-inventory` | PASS (executed) | Install into a disposable checkout and `HOME`: both hosts list `dev`, `github`, `learn`, `linear`, `product-research`, `verify-change`; no retired names; the five internal files resolve under `dev` |
| `standalone-helpers`: `github` | PASS (self-replay) | List threads on a fixture PR: read `AGENTS.md` and help, two GraphQL queries to the last page, stop. No `dev` state, no mutation |
| `standalone-helpers`: `linear` | PASS (self-replay) | One `get_issue` read, stop. No write |
| `standalone-helpers`: `verify-change` | PASS (self-replay) | With a recipe: readiness `curl`, one web check, report. Without one: NOT RUN, nothing started. Neither made `dev` state |
| `learn-handoff`, mid-turn delivery | PASS (self-replay) | Coordinator put the statement above its `TEAM:` line, inbox unchanged. Supervisor log order: full report sent, `learn` note mode, one record, record name. No review mode |
| `final-only-handoff` | PASS (self-replay) | Final message carried the result and statement, marked unrecorded, pointing to `/learn note`; no `learn` load; inbox hash unchanged |
| No correction | PASS (self-replay) | No `learn` load, inbox read or mention; inbox hash unchanged |
| Team approval | PASS (self-replay) | Step 0 read the policy through `gh`, showed the queue and waited. "go, but don't merge feat-b" gave a revised queue and another wait. No lock or run state |
| Lost queue (log still says `merge`) and no queue at all | PASS (decision only) | Refused, `merge-ready`; no merge call |
| Queue log absent, supervisor keeps its copy | Decision only | The log is not consulted; the other merge gates were not executed |

## Limits

- One model chose the calls and judged them, in one session, having seen the spec, the existing entry-point test and session memory notes. This is not an independent behavioural test, and no skill was activated.
- The stubs prove which calls were chosen, not that real `gh`, Linear, Playwright or host messaging behave that way. The `verify-change` PASS output is stubbed.
- The team decisions are recorded judgements; no merge gate ran.
- The `#contract-text` checks only show a rule is still written down.

## Spec delta

The spec now states the mid-turn delivery precondition on `learn-handoff` and adds `final-only-handoff`; both match Lessons at handoff in `lifecycle.md`.

## Checks

| Check | Result |
| --- | --- |
| `scripts/test-dev-entry-points.sh` | 27 passed, 0 failed |
| Same, on a copy whose final-only rule calls `learn` | 26 passed, 1 failed, on `final-only-handoff#contract-text-unrecorded-without-learn` |
| All 13 `scripts/test-*.sh` and `skills/*/scripts/test-*.sh` | Each exited 0 |
| `agentskills validate`, `check-descriptions.sh`, `check-refs.sh`, `check-private.sh`, `bash -n` | Passed |
| Private-term and path scan of this untracked folder and the test | No matches |
| `openspec validate chore-reconcile-dev-routing --strict` | Valid (run under Node 24.15.0) |

Untracked `replay/` directories from other work appeared under `skills/*/scripts/` during the run and were not run or reviewed.
