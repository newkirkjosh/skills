# Design note: Require evidence for a bug-fix root cause

| Option | For | Against |
|---|---|---|
| A. Define "established" in bug-fix step 2 and record it in `design.md` (step 4) | Targets the one place `dev` turns a diagnosis into artifacts; works without the user's global instructions | Not mechanically checkable |
| B. A general evidence rule in `SKILL.md` | Covers every playbook | Repeats the global rule; review and evaluator already have stricter ones |
| C. No change; rely on the global rule | Nothing to maintain | The public skill says "establish" with no definition, and the diagnosis isn't recorded for later roles |

**Choice:** A.

**Sacrifices:** other playbooks keep relying on their own rules and the user's global instructions.
