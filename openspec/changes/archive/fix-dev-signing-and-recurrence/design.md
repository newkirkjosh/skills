# Design note: Allow user-authorized unsigned change commits and narrow a recurring rule

| Option | For | Against |
|---|---|---|
| A. Condition the existing rules on the user's instructions and branch rules | The user decides; default stays "stop"; no new setting or script | Neither rule is mechanically checkable |
| B. Always allow unsigned change-branch commits | Simplest wording | Overrides users and repositories that want every commit signed |
| C. Leave the rules and handle each stop by hand | No change | Unattended runs keep stopping; review rounds keep growing one rule |

**Choice:** A.

**Sacrifices:** compliance rests on the agent reading the instructions; no test can enforce either rule.
