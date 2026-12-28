# merge-guidance Specification

## Purpose
How GitHub evidence consumers choose a permitted merge action for a specific caller and candidate.

## Requirements

### Requirement: Merge instructions respect the caller

GitHub guidance SHALL reserve the matched-head CLI command for an explicitly requested direct merge that passes repository policy on a base verified as having no merge queue. It SHALL defer team execution to the team gate and MUST NOT grant authority from a passing report.

#### Scenario: [merge-guidance/team-transport] Approved team candidate
- **WHEN** the supervisor holds an approved merge disposition and every gate passes
- **THEN** the only merge attempt is the team gate’s squash REST PUT with the verified head SHA followed by readback

#### Scenario: [merge-guidance/team-refusal] Server refuses direct merge
- **WHEN** the team PUT is rejected and readback shows the PR still open
- **THEN** the supervisor follows the refusal path without a second merge attempt on that head or a queue fallback

#### Scenario: [merge-guidance/direct-request] Authorized direct merge
- **WHEN** the user explicitly requests a particular direct merge, all gates pass, policy allows the CLI and the base is verified as having no merge queue
- **THEN** the direct guidance uses squash, branch deletion and a head match on the freshly verified SHA

#### Scenario: [merge-guidance/evidence-only] Evidence without authority
- **WHEN** only a status report was requested or the candidate touches an owner-reserved path
- **THEN** no merge action is attempted

#### Scenario: [merge-guidance/queued-target] Queued or unknown base
- **WHEN** a direct merge is requested and the base uses a merge queue or its queue status can't be read
- **THEN** no merge, queue or auto-merge action is attempted and the response says which of the two applies
