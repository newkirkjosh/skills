# Specs: retire the old workflow skills

## Story 1
When I open the skill list after the retirement, I want only `/dev` for development work plus the single-task skills, so I can't start a stale copy of a workflow.

### Acceptance criteria
- [ ] `skills/team`, `skills/learn`, `skills/discovery`, `skills/spec-writer`, `skills/arch-review` and `skills/cross-review` do not exist.
- [ ] `skills/dev`, `skills/github`, `skills/linear`, `skills/verify-change` and `skills/product-research` still exist and validate.
- [ ] Running `scripts/install.sh` against a temporary directory that already links every skill of the base tree removes the six dangling links and keeps the rest.

## Story 2
When a retired folder is deleted, I want its content to still be reachable in `dev`, so no rule, script or license notice is lost.

### Acceptance criteria
- [ ] Every file of the six folders at the base has a counterpart in `skills/dev/` whose differences are only pointers, frontmatter moved into `dev`'s, and wording the add PRs (#61, #62, #63, #66) changed on purpose.
- [ ] `skills/dev/scripts/cross-review.sh` and `test-cross-review.sh` are byte-identical to the deleted copies, executable, and unchanged by this PR.
- [ ] `dev`'s `LICENSE.txt` carries the notices of the deleted `LICENSE.txt` files, and `metadata.upstream` keeps each deleted skill's pinned URL.

## Story 3
When anyone, agent or person, follows a pointer in the repository, I want it to name something that exists, so no step dead-ends on a retired skill.

### Acceptance criteria
- [ ] A repository-wide search outside `openspec/` finds no mention that treats `team`, `learn`, `discovery`, `spec-writer`, `arch-review` or `cross-review` as an installed skill: no `/<name>` command, no "the `<name>` skill", no `skills/<name>` path, no "use <name>".
- [ ] Mentions that mean a workflow say `/dev <playbook>`, "`dev`'s `<x>` playbook" or name the `dev` reference file. Inside `skills/dev/`, a bare `team` means the `team` playbook, and `SKILL.md` says so once.
- [ ] No overlap-phase wording is left (two `team` entries, "either entry", two runner copies).
- [ ] `github` names `dev`, its `team` playbook and its review references instead of the retired skills, with its guidance otherwise unchanged.

## Story 4
When a PR is judged against this repository's Merge policy, I want it to reserve the files that exist and keep the same protection, so retiring the old copies widens no merge authority.

### Acceptance criteria
- [ ] The Merge policy lets an agent merge only under `dev`'s `team` playbook, or when the user asks.
- [ ] It still reserves `skills/dev/scripts/cross-review.sh` and `skills/dev/scripts/test-cross-review.sh`, and no longer names the deleted paths.
- [ ] Every other reservation and merge gate in the policy is unchanged.
- [ ] The `team` merge gate still refuses a policy that names only the retired `team` skill or a bare `team`.

## Story 5
When the change is checked, I want every repository check to pass, so the catalog stays releasable.

### Acceptance criteria
- [ ] Every command in `AGENTS.md`'s Testing list passes.
- [ ] `dev`'s behaviour is unchanged: edits under `skills/dev/` only remove the retired entry's wording and define `team`.
