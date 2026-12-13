### Scope Brief
- **Playbook:** change
- **Verbatim request:** "I approve, run it with /dev please" (approving the recommendation: "Add two sentences to the bug-fix playbook, and change nothing else. A root cause counts only once the failing source has been read and other plausible causes have been ruled out. `design.md` records that evidence.")
- **Interpreted scope:** `skills/dev/references/playbook-bug-fix.md` only. Step 2: a root cause is established only when the source that produces the failure has been read and the other plausible sources have been checked and ruled out, each with its evidence; a match on error text, a log line or a version number alone is a hypothesis; when it can't be established, the stop reports the open hypotheses and what would settle each. Step 4: the bug-fix `design.md` states the root cause, its evidence and the alternatives ruled out.
- **Also update:** nothing expected. Grep of `skills/` for "root cause" and "diagnos" found only `SKILL.md:92` (routes architectural root causes to `change`), `lifecycle.md:41` (comment if the diagnosis changed) and `scope-brief.md:5` (prose); none conflicts.
- **Deliverable type:** docs
- **Explicitly out of scope:** the review, evaluator and investigation references (their evidence rules are already as strict or stricter, or would only repeat the user's global rule); the user's global instructions (a separate repository); any general "every claim needs evidence" rule in `SKILL.md` (the user chose the bug-fix playbook only).
- **Size signal:** normal
- **Path:** bounded — wording in one existing `dev` reference, no interface change.
- **Known-and-accepted:** the rule is not mechanically checkable, so evaluation uses manual reading checks and no test author runs.
