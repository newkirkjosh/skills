# Tasks: dev discovery, spec and arch-review
**Change:** feat-dev-discovery-spec-arch
**Date:** 2026-11-30

## :catalog
- [ ] Copy `skills/discovery/SKILL.md`'s body to `skills/dev/references/playbook-discovery.md`, opening with its write scope and terminal report; keep its `cross-review` document-mode call; repoint its `arch-review` and `dev` pointers to `dev`'s references and routes.
- [ ] Copy `skills/arch-review/SKILL.md`'s body to `skills/dev/references/arch-review.md`, stating its callers (`spec-writer.md`, `playbook-investigation.md`), its write scope (none) and its terminal report (the recommendation).
- [ ] Copy `skills/spec-writer/SKILL.md`'s body to `skills/dev/references/spec-writer.md`, stating its callers, its write scope and terminal report (the verified change-folder path), the `/dev spec <feat-name>` artifact-only run (create or reuse the change worktree, write the folder there, no commit, push, issue or lifecycle), and reading `arch-review.md` for a change that isn't `bounded`.
- [ ] Extend route 2 of `skills/dev/SKILL.md` to `/dev discovery …` and `/dev spec <feat-name>`, matched by name only, without renumbering; route 1 exempts `/dev discovery` and checks the named change for `/dev spec`; route 3 names structure questions for investigation; Roles and Worktrees cover the two new playbooks; the description lists them.
- [ ] Repoint `playbook-change.md`, `playbook-bug-fix.md`, `playbook-investigation.md`, `lifecycle.md`, `scope-brief.md`, `AGENTS.md`'s internal-delegation example and `README.md`'s `dev` row.
- [ ] Leave `skills/discovery/`, `skills/spec-writer/`, `skills/arch-review/` unchanged, and `skills/dev/scripts/` unchanged except for the dev-state task below; say in the PR body that no route was renumbered (PR #59).
- [ ] After merging `origin/main` (#59): `dev-state.py` reports the design-approval stop for a folder with no `scope-brief.md`, a `design.md` and no `issues.md`; `dev-state.md` documents it; both test suites cover it. Route 2's `/dev spec` bullet names the archive check's fetch.
