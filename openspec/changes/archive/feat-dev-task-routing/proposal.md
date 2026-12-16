# Proposal: Task-matched routing for dev's named playbooks
**Change:** feat-dev-task-routing
**Story group:** none (issue #76: route named playbooks by task, not subcommand keywords)
**Date:** 2026-12-15

## Scope
`dev` routes a request that describes writing a spec, reviewing work or running product discovery to the `spec`, `review` or `discovery` playbook, after it shows the playbook and its write scope and the user confirms. The keywords `/dev spec`, `/dev review` and `/dev discovery` keep working as today, and a keyword followed by something that is not a valid target falls back to task matching. `team` is also selected by task; every `team` run shows its queue and starts only on the user's go-ahead, which limits what it may merge, and the `AGENTS.md` Merge policy states that grant.

## Rationale
`dev` is one entry point that routes work to playbooks, but four of them behave like subcommands: a user who describes the task ("write the spec for this", "review this change") is sent elsewhere, and "/dev spec it please" was read as a change called "it". The keywords were a safety choice when separate skills were folded into `dev`; a confirmation that shows the write scope keeps that safety without making the user learn keywords.

## Out of scope
- When `dev` itself loads: the catalog's explicit-invocation rule is unchanged.
- The write-free, setup, pickup and new-work routes, which already match by task.
- The spec-coverage gaps tracked in #80.
