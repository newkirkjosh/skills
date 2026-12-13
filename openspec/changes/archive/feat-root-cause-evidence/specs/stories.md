# Specs: Require evidence for a bug-fix root cause

## Story 1
When a `dev` bug-fix run diagnoses a failure, I want the root cause to count only after the failing source is read and the other plausible sources are ruled out, so I can trust the cause it files and fixes.

### Acceptance criteria
- [ ] Step 2 of the bug-fix playbook defines an established root cause: the source that produces the failure has been read, and the other plausible sources have been checked and ruled out, each with its evidence.
- [ ] A match on error text, a log line or a version number alone is called a hypothesis.
- [ ] When the root cause can't be established, the stop reports the missing evidence, the hypotheses still open and what would settle each, and creates no artifacts.

## Story 2
When a bug-fix change folder is written, I want its `design.md` to carry the root cause with its evidence and the alternatives ruled out, so I can check the diagnosis later.

### Acceptance criteria
- [ ] Step 4 of the bug-fix playbook requires `design.md` to state the root cause, its evidence and the alternatives ruled out.
- [ ] No other file under `skills/` changes, and nothing under `skills/` contradicts the new wording.
