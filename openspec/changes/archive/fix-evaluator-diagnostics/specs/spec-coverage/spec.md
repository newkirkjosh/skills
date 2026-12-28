## ADDED Requirements

### Requirement: Diagnostic-specific recovery advice

The evaluator SHALL preserve the checker’s reason for exit 2 and report INCOMPLETE. It SHALL recommend the setup playbook only for a missing coverage configuration or absent report or source declarations.

#### Scenario: [spec-coverage/report-link-diagnostic] Unsafe report
- **WHEN** the checker refuses a hard-linked report
- **THEN** the evaluator reports INCOMPLETE, names the path and hard-link reason, and omits setup advice

#### Scenario: [spec-coverage/configured-run-incomplete] Configured run lacks evidence
- **WHEN** the checker exits 2 for a missing spec directory or no fresh reports despite declared reports and sources
- **THEN** the evaluator includes the specific diagnostic in INCOMPLETE without suggesting setup

#### Scenario: [spec-coverage/setup-needed] Absent setup
- **WHEN** the configuration is missing or declares no reports or no sources
- **THEN** the evaluator names the missing input, reports INCOMPLETE and recommends the setup playbook’s draft PR

#### Scenario: [spec-coverage/failed-assertion] Failed test
- **WHEN** the checker exits 1 for a failed mapped test
- **THEN** the evaluator reports FAIL for the affected scenario without setup advice
