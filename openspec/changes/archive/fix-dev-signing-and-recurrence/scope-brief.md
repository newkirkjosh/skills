### Scope Brief
- **Playbook:** change
- **Verbatim request:** "Yes please use /dev on these fixes so that we can move forwards." (The fixes are two lessons drafted by a prior learn run after #58.)
- **Interpreted scope:** ship the three uncommitted edits already in this worktree: (1) `skills/dev/SKILL.md` Gotchas — signing/push failures stop the run unless the user's instructions allow unsigned commits on change branches (never the default branch) and no branch rule requires signatures; a push fallback only when the user's instructions name it. (2) `skills/dev/references/team-preflight.md` — the signing probe applies only when the run will sign commits. (3) `skills/dev/references/cross-review.md` — "Same-rule recurrence": after two consecutive passes break the same rule's previous fix, the next fix first considers removing or narrowing that mechanism, recorded in the ledger; findings are still fixed.
- **Also update:** nothing else expected; grep `skills/` for other "unsigned" / signing-probe wording that contradicts the new rule.
- **Deliverable type:** docs
- **Explicitly out of scope:** splitting `learn` back out of `dev` (a separate change, `feat-learn-skill`, running in parallel); the global CLAUDE.md (dotfiles, separate PR).
- **Size signal:** narrow
- **Path:** bounded — wording in three existing `dev` files, no interface change.
- **Known-and-accepted:** the edits were drafted by the coordinator's learn run, not an implementer; neither lesson is mechanically checkable, so evaluation uses manual checks.
