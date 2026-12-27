## ADDED Requirements

### Requirement: Development workflow entry points

The catalog SHALL expose development orchestration through dev and keep its internal playbooks and authoring references out of the standalone skill list. Learning and single-task helpers SHALL retain their independent entry points.

#### Scenario: [dev-routing/workflow-inventory] Catalog exposes the intended entry points
- **WHEN** a fresh catalog is installed into isolated host directories
- **THEN** dev resolves team, discovery, review, spec writing and architecture internally, with no standalone team, discovery, cross-review, spec-writer or arch-review skill

#### Scenario: [dev-routing/standalone-helpers] Single-task invocation stays bounded
- **WHEN** a user explicitly invokes github, linear or verify-change for a single task
- **THEN** the requested skill is available without starting a dev lifecycle or team run

#### Scenario: [dev-routing/learn-handoff] A qualifying correction reaches learning once
- **WHEN** a team coordinator reports one previously uncaptured qualifying correction at final handoff and the supervisor can deliver the full report to the user before the final message
- **THEN** the coordinator passes the statement without writing the inbox and the reporting supervisor calls standalone learn in note mode once after reporting the result

#### Scenario: [dev-routing/final-only-handoff] Only the final message reaches the user
- **WHEN** a qualifying correction reaches a supervisor that can deliver the report only in its final message
- **THEN** the supervisor includes the full result and lesson statement, marks it unrecorded and points to `/learn note` without invoking learn or writing the inbox
