# Cross-review

Codex, change mode, 12 passes in one round, converged at de49dd3 (merge base 7107df1).

## Findings

| ID | Pass | Finding | Disposition |
|---|---|---|---|
| X-1 | 1 | A named push fallback still hit the stop rule and the preflight dry run | fixed |
| X-2 | 1 | The recurrence trigger required the earlier fix to have added a case | fixed |
| X-3 | 2 | The signing probe did not say which branches' rules count | fixed, later superseded by removing the preflight lookup (X-16) |
| X-4 | 3 | A wrapper fallback could push for real in preflight | fixed |
| X-5 | 3 | A signature rule with `commit.gpgsign` off never told the run to sign | fixed |
| X-6 | 4 | Running the fallback as written could replace a failed delete with a publish | fixed |
| X-7 | 5 | The preflight probe never received the branch names | fixed, later superseded (X-16) |
| X-8 | 5 | The `team` worker prompt forbade the named fallback | fixed |
| X-9 | 5 | `commit.gpgsign=yes` skipped the probe | fixed |
| X-10 | 6 | Signing and push instructions never reached `team` workers | fixed |
| X-11 | 6 | The config was read outside the worktree it applies to | fixed |
| X-12 | 7 | Permission for some branches could skip the probe | fixed |
| X-13 | 8 | A never-created layer branch could force the probe | fixed, later superseded (X-16) |
| X-14 | 9 | A retried delete could remove a newer commit | fixed: the fallback only publishes |
| X-15 | 10 | Permission for one branch spread to the others | fixed |
| X-16 | 11 | A finished layer's rule could force the probe on a resumed run | fixed: preflight branch-rule lookup removed |
| X-17 | 12 | The probe has no branch-rule input | rejected: the trigger and its inputs are unchanged from before this change |
| X-18 | 12 | Preflight runs before the changes are resolved | rejected: routing resolves them before preflight loads |

Unresolved blockers: none.

## Accepted state

`team` preflight is an early check, not a guarantee: the user's permission skips the signing probe, and a change branch that still requires signatures stops that change at its first signed commit.

## Final pass output

> Team preflight lacks the inputs needed to make Story 2's signing decision reliably: it can skip a required probe or run one despite applicable unsigned permission.
>
> - [P2] Supply the signing trigger when unsigned permission is absent — `skills/dev/references/team-preflight.md:15-17`
> - [P2] Resolve scope before deciding whether unsigned permission covers it — `skills/dev/references/team-preflight.md:15`
