# spec-coverage Specification

## Purpose
Defines the spec-coverage capability: the behaviour its requirements state and its scenarios verify.

## Requirements

### Requirement: A retry after a cached run starts clean
When the evaluator's test run reports cached test results, every retry SHALL restart from deleting the declared reports and recording a fresh start time, so no report from an earlier run can be credited.

#### Scenario: [spec-coverage/retry-restarts-clean] A forced retry deletes reports and takes a new time first
- **WHEN** the evaluator's run of `test_command` reports cached test results and it reruns the command forced
- **THEN** before the forced run it runs `clean` again and records a new `--not-before` time, and the coverage check uses that new time

#### Scenario: [spec-coverage/restored-report-not-credited] A report the cached run restored is not credited
- **WHEN** a cached run restored a passing report with a fresh modification time and the forced retry does not write that report again
- **THEN** the report no longer exists when the check runs, and its scenario is not credited

### Requirement: Hard-linked reports are refused
`check` SHALL refuse a report file that has more than one hard link, before parsing it, with exit 2 naming the file.

#### Scenario: [spec-coverage/hardlinked-report-refused] A report hard-linked to a passing fixture exits 2
- **WHEN** a declared report is a hard link (link count 2) to a passing JUnit fixture under `openspec/`
- **THEN** `check` exits 2, names the report and says it has more than one hard link, and credits no scenario

#### Scenario: [spec-coverage/single-link-report-unchanged] A plain report is still checked
- **WHEN** every declared report is a regular file with one link
- **THEN** `check` behaves as before and exits 0 when every tagged test passed

### Requirement: The archive commit carries every file merge wrote
The archive action SHALL verify, after staging `openspec/specs`, that no file under it is ignored or untracked, whatever the user's git status settings, and otherwise restore `openspec/specs` and stop, naming the paths.

#### Scenario: [spec-coverage/ignored-new-capability-stops] A new capability under an ignore rule stops the archive
- **WHEN** `merge` writes a new capability whose path matches an ignore rule, and `git add -- openspec/specs` stages nothing for it
- **THEN** the post-staging check finds the `!!` path, `openspec/specs` is restored, the change folder is not moved, and the stop names the path

#### Scenario: [spec-coverage/tracked-archive-unchanged] A normal archive proceeds
- **WHEN** every file `merge` wrote is staged
- **THEN** the post-staging check shows only staged entries, with no `!!` or `??` line, and the archive continues as before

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
