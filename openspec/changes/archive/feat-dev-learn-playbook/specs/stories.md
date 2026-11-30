# Specs: dev learn playbook

## Story 1: `/dev learn` runs the learning loop
When I say `/dev learn …`, `/dev learn note` or `/dev learn review`, I want `dev` to run the same procedure `/learn` runs today, so `/dev` is the only command I need.

### Acceptance criteria
- [ ] A request starting `/dev learn` selects `references/playbook-learn.md`, after the interrupted-sync check and before the write-free, setup, pickup and new-work routes; `/dev team` still selects the `team` playbook, and no route number changes.
- [ ] Wording without the playbook's name ("learn from that correction", "review my lessons") never selects it, and a numbered `team` re-invocation never does.
- [ ] Inside the playbook, `note` and `review` select note and review mode, and anything else the default flow, as the `learn` skill's mode table does; note and review load `references/learn-inbox.md`.
- [ ] The playbook and its inbox reference give the same procedure as `skills/learn/` (catalog location, lesson, owner, isolated edit, correction, verification, handoff; note and review modes), with every reference resolving to a file in `skills/dev/`.
- [ ] The playbook states its write scope and terminal report first, as the other playbooks do; its authority ends at the diff and report, and commit, push and PR still need separate authority; no shared `dev` rule requires it to reach merge-ready, and an outside-catalog edit the request authorizes stays allowed.
- [ ] The session running it is not a `dev` coordinator: no Scope Brief, change folder, lifecycle worktree or role spawns are required of it.

## Story 2: provenance is kept and the old skill is untouched
I want the adapted `learn` content attributed and diffable against upstream, and the old skill frozen.

### Acceptance criteria
- [ ] `dev`'s `license:` names the adapted `learn` part; `metadata.upstream` is a space-separated list of commit-pinned URLs including the `dev`, `team` and `learn` pins; the skill still validates.
- [ ] `skills/learn/` is byte-for-byte unchanged, and no file outside `skills/dev/`, `README.md`, `AGENTS.md`'s Merge policy clause on where non-`team` playbooks stop, and this change folder changes.

For an explicitly selected existing change edit worktree, the interrupted-sync check still runs first against that change (journal and merge guard); unrelated changes never block ordinary learn requests.
