# Proposal: Allow user-authorized unsigned change commits and narrow a recurring rule
**Change:** fix-dev-signing-and-recurrence
**Story group:** none (two lessons from the run that closed #58)
**Date:** 2026-12-08

## Scope
`dev` follows the user's instructions on unsigned change-branch commits and on a push fallback instead of always stopping, its `team` preflight skips the signing probe when that permission covers every change branch and passes it to workers, and a cross-review that keeps breaking the same rule's last fix first considers removing or narrowing that rule.

## Rationale
The signing gotcha forbade unsigned commits even when the user's instructions allowed them and the default branch is signed by the squash merge, so unattended runs stopped on a locked agent for no gain. Review rounds spent passes adding cases to one inferring rule that the next pass broke again.

## Out of scope
- Splitting `learn` back out of `dev` (a separate change).
- The user's global instructions (a separate repository).
- The review pass limit, convergence rule and merge gates.
