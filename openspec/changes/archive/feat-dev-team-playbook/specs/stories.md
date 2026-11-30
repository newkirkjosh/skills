# Specs: dev team playbook

## Story 1: `/dev team` runs a batch
When I say `/dev team <changes>`, I want `dev` to run the same supervised batch `/team` runs today, so `/dev` is the only command I need.

### Acceptance criteria
- [ ] `/dev team …` selects `references/playbook-team.md`, after the interrupted-sync check and before the write-free, setup, pickup and new-work routes, even when a named change has existing state or the wording reads like a status or setup ask.
- [ ] Wording without the playbook's name ("run these changes in parallel") never selects it.
- [ ] A numbered `team` re-invocation of a coordinator ("Use the dev skill for <feat-name> again, invocation <i>: …") still goes to pickup, never to the `team` playbook.
- [ ] The playbook and its three references give the same procedure as `skills/team/` (lock, preflight, scope, order, launch, supervise, merge gate, report), with every reference resolving to a file in `skills/dev/`, and run state still at `<common git dir>/team/`.
- [ ] The playbook states its write scope and terminal report first, as the other playbooks do.

## Story 2: both `team` entries may merge during the overlap
While both `/team` and `/dev team` exist, I want a coordinator started by either to be treated alike and either supervisor to be able to merge after re-checking every gate, so in-flight runs keep working.

### Acceptance criteria
- [ ] `dev`'s invocation boundary lets the `team` skill or the `team` playbook start and re-invoke a coordinator, and says only those two merge; every other `dev` playbook stops at merge-ready.
- [ ] `AGENTS.md` Merge policy lets an agent merge under either entry, with every gate and hand-back path unchanged.
- [ ] `skills/team/` is byte-for-byte unchanged.

## Story 3: provenance is kept
I want the adapted `team` content attributed and diffable against upstream.

### Acceptance criteria
- [ ] `dev`'s `license:` names the adapted `team` part; `metadata.upstream` is a space-separated list of commit-pinned URLs including the `dev` and `team` pins; the skill still validates.
