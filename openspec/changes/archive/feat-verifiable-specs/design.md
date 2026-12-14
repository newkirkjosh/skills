# Design: verifiable specs in `dev`

## Decision
Four structural questions: who proves a scenario is tested, who merges deltas into the living spec at archive, how a scenario's identity reaches the test runner's report, and where a project tells `dev` how to find its tests and reports.

Fixed by the owner: OpenSpec-format requirements with scenarios; RFC-style rationale in `design.md`; per-scenario proof from the test runner's report; duvet deferred.

## Current responsibilities (read in this worktree)

| Part | Today | Problem |
|---|---|---|
| `spec-writer.md` | writes `specs/stories.md` (job stories, acceptance checkboxes); archive action is a `git mv` | no requirements or scenarios; no living spec; nothing current to verify against |
| `test-author.md`, `evaluator.md` | already accept "requirements with scenarios; treat each scenario as a story" | the evaluator maps items to tests by reading; a skipped test for one scenario can sit behind a passing one |
| `lifecycle.md` Phase 3 / Phase 4 step 4 | evaluator before archive; archive move as the candidate head's last commit | the evaluator sees deltas only, the living spec is never updated |
| `playbook-bug-fix.md`, `scope-brief.md` | write or read `specs/` as stories | must accept requirements with scenarios |
| `linear` / `github` `openspec-issues.md` | read `specs/stories.md` for issue bodies | break on a folder with only `specs/<capability>/spec.md` |
| `playbook-setup.md` | no spec or coverage CI | nothing stops a merge with an unproven scenario |

## Options: who proves scenario coverage

| | A: bundled script in `dev/scripts/` | B: evaluator judgment only (tighter wording) | C: adopt duvet |
|---|---|---|---|
| Simplicity | one Python script (stdlib XML parsing), one test | no new file | new toolchain (Rust/cargo), config, snapshot, comment style per language |
| Testability | offline test with fixture specs, sources and JUnit files | untestable; relies on the evaluator noticing | tested upstream, but not at scenario level |
| Scalability | any runner that emits JUnit XML | degrades with suite size | per requirement only; scenarios invisible |
| Maintainability | parsing rules in one place | rules in prose, drift-prone | snapshot regeneration gotchas (cwd, stale TOMLs, format flag) |

## Options: who merges deltas at archive

| | A: the same bundled script merges | B: coordinator applies delta rules from prose | C: call `openspec archive` |
|---|---|---|---|
| One implementation | yes: the checker's "effective spec" and the archive merge are the same code | no: Python computes the effective spec, prose does the merge, and they drift | no: CLI merges, our checker re-implements it |
| Fit | keeps `openspec/changes/archive/<feat-name>/`, which detection, pickup and Phase 6 rely on | same | moves to a dated `archive/YYYY-MM-DD-<name>/` folder, breaking detection; hard CLI dependency |
| Safety | refuses the whole merge on any mismatch, writes nothing | depends on the coordinator | CLI behaviour on conflicts is outside our tests |

## Options: scenario identity

| | A: slug ID in the heading, verbatim in test names | B: sequential number (`S003`) in the heading | C: separate manifest |
|---|---|---|---|
| Parallel changes | two changes collide only by adding the same slug in one capability, which is a real duplicate | two in-flight changes both take the next number; collision found only at merge | manifest edits conflict |
| Survives into the report | yes, in JUnit `testcase` names | yes | yes, but a second copy that drifts |
| Renaming a scenario | title changes freely; the slug never does | same | manifest edit |

## Options: where a project declares its tests and reports

The owner asked for this to live in a config file, with every project holding one, and for `dev` to suggest a draft PR that adds it.

| | A: `openspec/coverage.toml` | B: `openspec/coverage.yaml` | C: a `## Spec coverage` section in `AGENTS.md` |
|---|---|---|---|
| Script reads it directly | yes: `tomllib` is in the Python standard library (3.11+) | no: no stdlib YAML parser; the catalog allows no `pip install`, so the agent or CI would have to translate it into flags | no: prose, parsed by the agent |
| One source for evaluator and CI | yes | only through a translation step that can drift | the agent and CI read it differently |
| Codex sees it | through a one-line pointer in `AGENTS.md` | same | yes |

## Recommendation

- **One script, three subcommands: `dev/scripts/spec-coverage.py`** (stdlib only, `python3 -I`, per the catalog's rule for real parsing).
  - `effective --living <dir> --change <dir>`: prints the living spec with the change's deltas applied (in memory); with `--out` it always creates the directory, empty when the result has no capabilities.
  - `merge --living <dir> --change <dir>`: applies the same deltas to `openspec/specs/`. Before writing anything it checks every delta: MODIFIED, REMOVED and RENAMED must name an existing requirement; after applying every delta, each requirement name and each scenario ID must be unique in its capability, and each ID's capability prefix must match the spec it sits in (whatever delta introduced it: ADDED, MODIFIED or RENAMED). Any failure writes nothing and exits non-zero naming each problem. `effective` runs the same checks.
  - `check --spec <effective spec> --sources <glob>... --reports <junit>... --not-before <epoch>`: the expected inventory is every **test token** found in test sources. A test token is a scenario ID plus a key unique among that scenario's tests, `<capability>/<slug>#<key>`, so each test keeps its own identity. Fails when the same token appears in two places in source (each token names exactly one test; repeats in the JUnit report are parameterized instances and are allowed); a scenario has no token in source; a token has no JUnit `testcase` whose name contains it; any testcase carrying a token is skipped (a `<skipped>` child, or or a `status`/`result` attribute that is not a passing value: each attribute present on a testcase, blank or whitespace-only included, must be one of run, ran, executed, pass, passed, success, succeeded, ok or completed, checked independently), errored or failing; a token names a scenario the effective spec lacks (a token found only in a report is validated the same way, and never credits a scenario); a `[pending]` scenario ID is not in the spec or not on the `Scenarios:` line of a later layer of its change; or a listed report is missing or older than `--not-before`. Parameterized instances share their test's token: at least one must run and every one must pass. Output is one line per offending scenario or token with its reason. Exit codes: 0 when all pass; 1 for any coverage failure, including a partial report set (some listed reports missing or stale); 2 when there is no evidence at all (no config file, a missing spec directory, an unsafe `reports` or `sources` path, or none of the listed reports exists fresh); an existing spec directory with no scenarios passes as "0 scenarios" when nothing is tagged. The evaluator maps 1 to FAIL and 2 to INCOMPLETE.
- **Scenario IDs** are `<capability>/<slug>` (lowercase letters, digits, hyphens), written as `#### Scenario: [<capability>/<slug>] <title>` (or, only if `openspec validate --strict` rejects that prefix, as an `ID: <capability>/<slug>` line directly under the heading; the script reads whichever form the project uses), fixed at creation. Uniqueness is enforced in the effective spec; not reusing a removed ID is a writing rule the script can't check. RENAMED changes a requirement name, never a scenario ID. A test's runner-visible name carries one token per scenario it covers (`onboarding/empty-name#rejects-blank`). Grammar: capability and slug each match `[a-z0-9-]+`; the key matches `[a-z0-9-]*[a-z0-9]` (it can't end in a hyphen, so `a/b#kk-` is not a token), making a token `[a-z0-9-]+/[a-z0-9-]+#[a-z0-9-]*[a-z0-9]`. The same pattern is used for scenario IDs in the spec, extraction from source and matching in reports. Extraction and matching use the same rule: a token counts only when the characters on both sides are not ASCII letters (either case), digits, `_`, `-`, `/` or `#`, so `onboarding/empty#a` never matches inside `onboarding/empty-name#a`, `onboarding/empty#ab` or `onboarding/empty#a_b`.
- **Project declaration: A, `openspec/coverage.toml`**, with `test_command` (writes JUnit XML), `reports` (paths) and `sources` (globs). plus an optional `[pending]` table: one key per layered change (its `<feat-name>`), each an array of scenario IDs that change's later layers deliver (a pending scenario needs no source token). The script accepts an ID only when that change's `tasks.md` (active or archived) lists it on the `Scenarios:` line of a layer after the first and that layer has no `Evaluated at:` line in the change's `sprint-contract.md` (the script refuses an ID whose layer is evaluated), so a single-layer PR can't exempt a scenario. A PR may change only its own change's key; the evaluator reports FAIL when the head's `coverage.toml` adds or changes another change's key relative to `base/`. A `clean --config` subcommand deletes the declared reports before a test run, refusing unsafe paths (exit 2, nothing deleted). `check --config openspec/coverage.toml` reads it; flags override it for tests. The project's `AGENTS.md` carries one line pointing at the file, so Codex finds it.
- **Draft PR first**: `playbook-setup.md` reports the coverage file present or missing, drafts it from the repository's facts (test runner, its JUnit option, test directories), and on approval opens it as a **draft** PR on `chore/dev-setup` before any change relies on it. When a lifecycle run finds no coverage file, the evaluator reports INCOMPLETE naming it, and the coordinator's stop suggests the setup playbook to open that draft PR. This lives in `dev`, not a new skill: catalog skills are explicit-use only and can't suggest themselves.
- **Fresh evidence**: the evaluator and CI run `clean` on the declared report paths, record the time, run the declared test command, then pass that time as `--not-before`; a report left from an earlier run is refused.
- **Effective spec**: before archive the evaluator runs `effective` (over every active change folder; with none it copies the living spec) then `check`; the archive commit runs `merge` then `git mv`; CI runs `check` against the merged living spec at the PR head. `openspec validate --specs --strict --no-interactive` runs after `merge` when the CLI is on `PATH`, and the run says so when it isn't; `--all` is avoided because it rejects any active legacy `stories.md` folder (found in the replay on openspec 1.5.0).
- **Compatibility**: `spec-writer.md`, the role files, `playbook-bug-fix.md`, `scope-brief.md` and both `openspec-issues.md` references accept either `specs/stories.md` or `specs/<capability>/spec.md`. A stories-only folder skips the script and says so.

**What it sacrifices**: a project must emit JUnit XML, keep `openspec/coverage.toml`, and carry tokens in test names. TOML, not the YAML the owner first pictured, because the script must parse it with the standard library alone. Parameterized instances share one token, so a generator that silently drops an instance while another passes is not caught (accepted; see Decided at approval). Tokens make test names longer.

**When the alternative wins**: duvet, if requirement-to-code traceability for audits is later wanted; `openspec archive`, if `dev` drops its own archive path.

## Motivation
Given a spec, the owner wants `dev` output that is shown, not asserted, to be tested against it.

## Drawbacks
More ceremony per change (IDs, deltas) and one config file per project. Existing projects need a JUnit-emitting test task before the checker helps. The change touches about thirteen files across three skills in one PR (this repo has no layers), so review and evaluation are heavier than usual.

## Decided at approval
- **Parameterized tests**: the limitation above is accepted; no instance count in tokens.
- **No coverage file**: INCOMPLETE, with the setup playbook's draft PR suggested.

## Open questions
- **Heading format**: `openspec validate --strict` acceptance of the `[id]` prefix in scenario headings is unverified; check it first during implementation; the `ID:` line form above is the fallback, and Story 1 allows either.
