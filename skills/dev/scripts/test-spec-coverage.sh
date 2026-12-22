#!/usr/bin/env bash
# Tests for spec-coverage.py (effective, merge, check) using throwaway fixture
# trees, hand-written JUnit XML and no network.
# usage: bash test-spec-coverage.sh   (needs bash, python3 >= 3.11, diff, sha256sum)
#
# CLI contract pinned here:
#   effective --living DIR --change DIR [--out DIR]   stdout: effective spec text; --out writes the tree
#   merge     --living DIR --change DIR               writes the living tree; exit 1 and writes nothing on refusal
#   check     --spec DIR [--config FILE] [--sources GLOB...] [--reports FILE...] [--not-before EPOCH]
#     DIR layout is <dir>/<capability>/spec.md; the change folder holds <change>/specs/<capability>/spec.md.
#     Flags override the config keys `sources` and `reports`; `check` never runs `test_command`.
#     Exit 0 all covered; 1 coverage failure (also a partial report set); 2 no evidence at all.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/spec-coverage.py"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
pass=0 fail=0
check() { if eval "$2"; then pass=$((pass + 1)); echo "ok   $1"; else fail=$((fail + 1)); echo "FAIL $1"; fi; }

out="" rc=0 root=""
sc() { (cd "$root" && python3 -I "$script" "$@"); }
run() { out=$(sc "$@" 2>&1); rc=$?; }
rc_eq() { [ "$rc" -eq "$1" ]; }
has() { printf '%s\n' "$out" | grep -qF -- "$1"; }
lacks() { ! has "$1"; }
# Whole-token match on the output, so "a/b#k" is not found inside "a/b#kk".
has_tok() { printf '%s\n' "$out" | grep -qE -- "(^|[^A-Za-z0-9_/#-])$1(\$|[^A-Za-z0-9_/#-])"; }
lacks_tok() { ! has_tok "$1"; }
tree_hash() { (cd "$1" && find . -type f | LC_ALL=C sort | xargs -r sha256sum | sha256sum); }

n=0
new_root() { n=$((n + 1)); root="$work/r$n"; mkdir -p "$root/openspec/specs" "$root/tests" "$root/reports"; }
now=$(date +%s)
nb=$((now - 3600))

# junit FILE "name|status"...  status: pass | skip | fail | error | ATTR=VALUE (a bare testcase attribute, e.g. status=notrun)
junit() {
  local f="$1"; shift
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<testsuites><testsuite name="suite">'
    local a name st
    for a in "$@"; do
      name="${a%|*}"; st="${a##*|}"
      case "$st" in
        pass) echo "<testcase classname=\"c\" name=\"$name\" time=\"0.1\"/>" ;;
        skip) echo "<testcase classname=\"c\" name=\"$name\"><skipped message=\"s\"/></testcase>" ;;
        fail) echo "<testcase classname=\"c\" name=\"$name\"><failure message=\"boom\">trace</failure></testcase>" ;;
        error) echo "<testcase classname=\"c\" name=\"$name\"><error message=\"boom\">trace</error></testcase>" ;;
        status=*|result=*) echo "<testcase classname=\"c\" name=\"$name\" ${st%%=*}=\"${st#*=}\" time=\"0.1\"/>" ;;
      esac
    done
    echo '</testsuite></testsuites>'
  } > "$f"
}
# src FILE token... : one runner-visible test per token
src() { local f="$1"; shift; : > "$f"; local t; for t in "$@"; do printf 'test("%s covers it")\n' "$t" >> "$f"; done; }

# Three-scenario spec for `check` fixtures (prefix form).
spec3() {
  mkdir -p "$root/spec/onboarding"
  cat > "$root/spec/onboarding/spec.md" <<'EOF'
# onboarding Specification

## Purpose
Onboarding.

## Requirements

### Requirement: Name validation
The system SHALL reject blank names.

#### Scenario: [onboarding/empty-name] Blank name
- **WHEN** the name is blank
- **THEN** the form is rejected

#### Scenario: [onboarding/long-name] Long name
- **WHEN** the name exceeds 80 characters
- **THEN** the form is rejected

### Requirement: Name trimming
The system SHALL trim names.

#### Scenario: [onboarding/trim] Whitespace trimmed
- **WHEN** the name has outer spaces
- **THEN** they are removed
EOF
}
base_tokens=(onboarding/empty-name#rejects-blank onboarding/long-name#limit onboarding/trim#strips)
base_pass=("onboarding/empty-name#rejects-blank rejects blank|pass" "onboarding/long-name#limit long names|pass" "onboarding/trim#strips trims|pass")
# A fresh check fixture: spec, source with all three tokens, one report with all passing.
base() { new_root; spec3; src "$root/tests/a.txt" "${base_tokens[@]}"; junit "$root/reports/j.xml" "${base_pass[@]}"; }
ck() { run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb" "$@"; }

check "script exists" '[ -f "$script" ]'

# ---- check: the pass case and the ways it fails ----
base; ck
check "check: all scenarios covered and passing exits 0" 'rc_eq 0'

base; junit "$root/reports/j.xml" "${base_pass[@]:0:2}"; ck
check "check: token with no testcase in the report exits 1" 'rc_eq 1'
check "check: missing testcase names its token" 'has_tok onboarding/trim#strips && lacks_tok onboarding/empty-name#rejects-blank'

base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/trim#strips; ck
check "check: scenario with no token in source exits 1" 'rc_eq 1'
check "check: untagged scenario is named by ID" 'has_tok onboarding/long-name'

base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips trims|fail"; ck
check "check: failing testcase exits 1" 'rc_eq 1'
check "check: failing testcase names its scenario" 'has onboarding/trim'
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips trims|error"; ck
check "check: errored testcase exits 1" 'rc_eq 1'
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips trims|skip"; ck
check "check: skipped testcase exits 1" 'rc_eq 1'

# skipped test hidden by a passing one (two tests for one scenario)
base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit onboarding/trim#one onboarding/trim#two
junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#one a|pass" "onboarding/trim#two b|skip"; ck
check "check: skipped second test beside a passing one exits 1" 'rc_eq 1'
check "check: names the skipped test's token, not the passing one" 'has_tok onboarding/trim#two && lacks_tok onboarding/trim#one'

# second tagged test that never ran beside a passing one
base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit onboarding/trim#one onboarding/trim#two
junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#one a|pass"; ck
check "check: second tagged test absent from the report exits 1" 'rc_eq 1'
check "check: names the absent test's token" 'has_tok onboarding/trim#two && lacks_tok onboarding/trim#one'

# parameterized: instances share one token
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips case 1|pass" "onboarding/trim#strips case 2|fail" "onboarding/trim#strips case 3|pass"; ck
check "check: parameterized test with one failing instance exits 1" 'rc_eq 1'
check "check: failing instance names the token" 'has_tok onboarding/trim#strips'
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips case 1|pass" "onboarding/trim#strips case 2|pass" "onboarding/trim#strips case 3|pass"; ck
check "check: parameterized test with every instance passing exits 0" 'rc_eq 0'
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips case 1|pass" "onboarding/trim#strips case 2|skip"; ck
check "check: parameterized test with a skipped instance exits 1" 'rc_eq 1'

# one test name carrying two scenario tokens covers both
base; src "$root/tests/a.txt" onboarding/long-name#limit
printf 'test("onboarding/empty-name#rejects-blank onboarding/trim#strips both")\n' >> "$root/tests/a.txt"
junit "$root/reports/j.xml" "${base_pass[1]}" "onboarding/empty-name#rejects-blank onboarding/trim#strips both|pass"; ck
check "check: one testcase carrying two tokens covers both scenarios" 'rc_eq 0'
junit "$root/reports/j.xml" "${base_pass[1]}" "onboarding/empty-name#rejects-blank onboarding/trim#strips both|skip"; ck
check "check: a skipped multi-token testcase fails every scenario it carries" 'rc_eq 1 && has_tok onboarding/empty-name#rejects-blank && has_tok onboarding/trim#strips'

# untagged tests and extra reports
base; junit "$root/reports/j.xml" "${base_pass[@]}" "unrelated test|fail"; ck
check "check: failing testcase without a token is ignored" 'rc_eq 0'
base; junit "$root/reports/a.xml" "${base_pass[0]}" "${base_pass[1]}"; junit "$root/reports/b.xml" "${base_pass[2]}"
run check --spec spec --sources 'tests/*.txt' --reports reports/a.xml reports/b.xml --not-before "$nb"
check "check: tokens split across two reports exit 0" 'rc_eq 0'
mkdir -p "$root/tests/more"; src "$root/tests/more/b.txt" onboarding/trim#strips; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit
run check --spec spec --sources 'tests/*.txt' 'tests/more/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: several --sources globs are all read" 'rc_eq 0'

# unknown token / repeated token
base; src "$root/tests/a.txt" "${base_tokens[@]}" onboarding/ghost#x; junit "$root/reports/j.xml" "${base_pass[@]}" "onboarding/ghost#x g|pass"; ck
check "check: token naming an unknown scenario exits 1" 'rc_eq 1 && has onboarding/ghost'
base; src "$root/tests/b.txt" onboarding/trim#strips; ck
check "check: token repeated across two source files exits 1" 'rc_eq 1 && has_tok onboarding/trim#strips'
base; printf 'test("onboarding/trim#strips again")\n' >> "$root/tests/a.txt"; ck
check "check: token repeated within one source file exits 1" 'rc_eq 1 && has_tok onboarding/trim#strips'

# whole-token matching, report side: lookalike names never satisfy a#k
new_root; mkdir -p "$root/spec/a"
cat > "$root/spec/a/spec.md" <<'EOF'
# a Specification

## Requirements

### Requirement: Thing
The system SHALL do it.

#### Scenario: [a/b] The thing
- **WHEN** x
- **THEN** y
EOF
src "$root/tests/a.txt" 'a/b#k'
junit "$root/reports/j.xml" "a/b-c#k lookalike|pass" "a/b#kk lookalike|pass" "a/b#k_x lookalike|pass" "x/a/b#k lookalike|pass" "Aa/b#k lookalike|pass"; ck
check "check: lookalike report names do not satisfy a/b#k" 'rc_eq 1 && has_tok a/b#k'
junit "$root/reports/j.xml" "a/b#k_x lookalike|fail" "x/a/b#k lookalike|fail" "Aa/b#k lookalike|fail" "a/b#k exact|pass" "a/b#k. punct|pass"; ck
check "check: exact token passes beside failing non-token lookalikes" 'rc_eq 0'
junit "$root/reports/j.xml" "a/b-c#k neighbour|fail" "a/b#kk neighbour|fail" "a/b#k exact|pass"; ck
check "check: failing whole-token neighbours fail as themselves, not as a/b#k" 'rc_eq 1 && has "a/b-c#k" && has "a/b#kk" && ! has "a/b#k:"'
junit "$root/reports/j.xml" "[a/b#k] bracketed|pass"; ck
check "check: brackets and spaces count as token boundaries" 'rc_eq 0'

# whole-token matching, source side
for variant in 'a/b#k_x' 'x/a/b#k' 'Aa/b#k' 'a/b#kk-' 'a#b/b#k'; do
  src "$root/tests/a.txt" "$variant"; junit "$root/reports/j.xml" "a/b#k exact|pass"; ck
  check "check: source text $variant is not a token for a/b#k" 'rc_eq 1 && has_tok a/b'
done
src "$root/tests/a.txt" 'a/b-c#k'; junit "$root/reports/j.xml" "a/b#k exact|pass" "a/b-c#k x|pass"; ck
check "check: source token a/b-c#k is its own token, unknown here" 'rc_eq 1 && has a/b-c'

# ---- check: freshness and evidence ----
base; touch -d "@$((now - 7200))" "$root/reports/j.xml"; ck
check "check: only stale reports exit 2" 'rc_eq 2 && has reports/j.xml'
base; junit "$root/reports/old.xml" "${base_pass[@]}"; touch -d "@$((now - 7200))" "$root/reports/old.xml"
run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml reports/old.xml --not-before "$nb"
check "check: a stale report beside a fresh one exits 1 naming it" 'rc_eq 1 && has reports/old.xml'
base; run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml reports/gone.xml --not-before "$nb"
check "check: a missing report beside a fresh one exits 1 naming it" 'rc_eq 1 && has reports/gone.xml'
base; run check --spec spec --sources 'tests/*.txt' --reports reports/gone.xml reports/gone2.xml --not-before "$nb"
check "check: no listed report present exits 2" 'rc_eq 2 && has reports/gone.xml'
base; touch -d "@$((now - 7200))" "$root/reports/j.xml"; run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml
check "check: without --not-before an old report is accepted" 'rc_eq 0'

# ---- check: config ----
base
cat > "$root/coverage.toml" <<'EOF'
test_command = "touch ran-marker"
reports = ["reports/j.xml"]
sources = ["tests/*.txt"]
EOF
run check --config coverage.toml --spec spec --not-before "$nb"
check "check: config supplies reports and sources" 'rc_eq 0'
check "check: check never runs test_command" 'rc_eq 0 && [ ! -e "$root/ran-marker" ]'
run check --config coverage.toml --spec spec --reports reports/other.xml --not-before "$nb"
check "check: --reports overrides the config's reports" 'rc_eq 2 && has reports/other.xml'
mkdir -p "$root/alt"; src "$root/alt/t.txt" onboarding/empty-name#rejects-blank
run check --config coverage.toml --spec spec --sources 'alt/*.txt' --not-before "$nb"
check "check: --sources overrides the config's sources" 'rc_eq 1 && has_tok onboarding/long-name'
printf 'reports = ["reports/gone.xml"]\nsources = ["tests/*.txt"]\n' > "$root/coverage.toml"
run check --config coverage.toml --spec spec --not-before "$nb"
check "check: config naming only absent reports exits 2" 'rc_eq 2 && has reports/gone.xml'
run check --config openspec/coverage.toml --spec spec --not-before "$nb"
check "check: a missing config file exits 2 and names it" 'rc_eq 2 && has openspec/coverage.toml'

# ---- check: the ID: line heading form ----
new_root; mkdir -p "$root/spec/billing"
cat > "$root/spec/billing/spec.md" <<'EOF'
# billing Specification

## Requirements

### Requirement: Invoice totals
The system SHALL total invoices.

#### Scenario: Sum of lines
ID: billing/sum
- **WHEN** an invoice has lines
- **THEN** the total is their sum
EOF
src "$root/tests/a.txt" billing/sum#adds; junit "$root/reports/j.xml" "billing/sum#adds adds|pass"; ck
check "check: ID: line form is read as the scenario ID" 'rc_eq 0'
src "$root/tests/a.txt" billing/other#adds; junit "$root/reports/j.xml" "billing/other#adds adds|pass"; ck
check "check: ID: line form still demands a token for its scenario" 'rc_eq 1 && has billing/sum'

# ---- effective and merge ----
living_fixture() {
  new_root; mkdir -p "$root/living/onboarding" "$root/change/specs/onboarding"
  cat > "$root/living/onboarding/spec.md" <<'EOF'
# onboarding Specification

## Purpose
Onboarding.

## Requirements

### Requirement: Name validation
The system SHALL reject blank names.

#### Scenario: [onboarding/empty-name] Blank name
- **WHEN** the name is blank
- **THEN** the form is rejected

### Requirement: Name trimming
The system SHALL trim names.

#### Scenario: [onboarding/trim] Whitespace trimmed
- **WHEN** the name has outer spaces
- **THEN** they are removed

### Requirement: Legacy banner
The system SHALL show the legacy banner.

#### Scenario: [onboarding/banner] Banner shown
- **WHEN** the page loads
- **THEN** the banner shows
EOF
}
delta() { cat > "$root/change/specs/onboarding/spec.md"; }
lv() { cat "$root/living/onboarding/spec.md"; }
mg() { run merge --living living --change change; }
refused() { # description, offender...: merge exits 1, names the offenders, writes nothing, leaves no half-created capability
  local desc="$1"; shift; local before after o ok=1
  before=$(tree_hash "$root"); mg; after=$(tree_hash "$root")
  rc_eq 1 || ok=0
  for o in "$@"; do has "$o" || ok=0; done
  [ "$before" = "$after" ] || ok=0
  if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "ok   $desc"; else fail=$((fail + 1)); echo "FAIL $desc (rc=$rc)"; fi
  run effective --living living --change change
  check "$desc (effective refuses too)" 'rc_eq 1 && true'
}

living_fixture
delta <<'EOF'
## ADDED Requirements

### Requirement: Name length
The system SHALL cap names at 80 characters.

#### Scenario: [onboarding/too-long] Name too long
- **WHEN** the name exceeds 80 characters
- **THEN** the form is rejected

## MODIFIED Requirements

### Requirement: Name trimming
The system SHALL trim outer and inner whitespace (MODIFIED-BODY).

#### Scenario: [onboarding/trim] Whitespace trimmed
- **WHEN** the name has outer spaces
- **THEN** they are removed

#### Scenario: [onboarding/trim-inner] Inner whitespace collapsed
- **WHEN** the name has repeated inner spaces
- **THEN** they collapse to one

## REMOVED Requirements

### Requirement: Legacy banner
**Reason**: retired.
**Migration**: none.

## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
EOF
mkdir -p "$root/change/specs/billing"
cat > "$root/change/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Invoice totals
The system SHALL total invoices.

#### Scenario: [billing/sum] Sum of lines
- **WHEN** an invoice has lines
- **THEN** the total is their sum
EOF
cp -r "$root/living" "$root/living-merged"
before=$(tree_hash "$root/living")
run effective --living living --change change --out eff
check "effective: exits 0 for valid deltas" 'rc_eq 0'
check "effective: does not touch the living spec" 'rc_eq 0 && [ "$(tree_hash "$root/living")" = "$before" ]'
run effective --living living --change change
check "effective: prints the effective spec to stdout" 'rc_eq 0 && has "Name length" && has MODIFIED-BODY && lacks "Legacy banner"'
run merge --living living-merged --change change
check "merge: valid deltas exit 0" 'rc_eq 0'
merged=$(cat "$root/living-merged/onboarding/spec.md")
check "merge: ADDED requirement and its scenario are written" 'grep -q "Requirement: Name length" <<<"$merged" && grep -q "onboarding/too-long" <<<"$merged"'
check "merge: MODIFIED replaces the whole block" 'grep -q MODIFIED-BODY <<<"$merged" && ! grep -q "SHALL trim names" <<<"$merged" && grep -q "onboarding/trim-inner" <<<"$merged"'
check "merge: REMOVED deletes the requirement and its scenarios" '! grep -q "Legacy banner" <<<"$merged" && ! grep -q "onboarding/banner" <<<"$merged"'
check "merge: RENAMED changes the heading and keeps the scenario IDs" 'grep -q "Requirement: Name checks" <<<"$merged" && ! grep -q "Requirement: Name validation" <<<"$merged" && grep -q "onboarding/empty-name" <<<"$merged"'
check "merge: a capability absent from the living spec is created" '[ -f "$root/living-merged/billing/spec.md" ] && grep -q "billing/sum" "$root/living-merged/billing/spec.md"'
check "merge: leaves the change folder in place" 'rc_eq 0 && [ -f "$root/change/specs/onboarding/spec.md" ]'
check "effective and merge produce the same tree" 'diff -r "$root/eff" "$root/living-merged" >/dev/null'

# merge then check against the merged living spec, and REMOVED requirements stop needing tests
src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/trim#strips onboarding/trim-inner#collapses onboarding/too-long#limit billing/sum#adds
junit "$root/reports/j.xml" "onboarding/empty-name#rejects-blank a|pass" "onboarding/trim#strips a|pass" "onboarding/trim-inner#collapses a|pass" "onboarding/too-long#limit a|pass" "billing/sum#adds a|pass"
run check --spec living-merged --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: the merged living spec is covered without tests for the REMOVED requirement" 'rc_eq 0'
run check --spec eff --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: the effective spec (--out) is accepted as --spec" 'rc_eq 0'
src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/trim#strips onboarding/trim-inner#collapses onboarding/too-long#limit billing/sum#adds onboarding/banner#shows
junit "$root/reports/j.xml" "onboarding/empty-name#rejects-blank a|pass" "onboarding/trim#strips a|pass" "onboarding/trim-inner#collapses a|pass" "onboarding/too-long#limit a|pass" "billing/sum#adds a|pass" "onboarding/banner#shows a|pass"
run check --spec living-merged --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: a leftover token for the REMOVED scenario exits 1" 'rc_eq 1 && has onboarding/banner'

# refusals: each writes nothing
living_fixture
delta <<'EOF'
## MODIFIED Requirements

### Requirement: Ghost requirement
The system SHALL haunt.

#### Scenario: [onboarding/ghost] Haunted
- **WHEN** a
- **THEN** b
EOF
refused "merge: MODIFIED of a missing requirement is refused" "Ghost requirement"

living_fixture
delta <<'EOF'
## REMOVED Requirements

### Requirement: Ghost requirement
**Reason**: x.
**Migration**: none.
EOF
refused "merge: REMOVED of a missing requirement is refused" "Ghost requirement"

living_fixture
delta <<'EOF'
## RENAMED Requirements
- FROM: `### Requirement: Ghost requirement`
- TO: `### Requirement: Spectre`
EOF
refused "merge: RENAMED of a missing requirement is refused" "Ghost requirement"

living_fixture
delta <<'EOF'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name trimming`
EOF
refused "merge: RENAMED onto an existing requirement name is refused" "Name trimming"

living_fixture
delta <<'EOF'
## ADDED Requirements

### Requirement: Name trimming
The system SHALL trim again.

#### Scenario: [onboarding/trim-again] Trimmed again
- **WHEN** a
- **THEN** b
EOF
refused "merge: ADDED duplicate requirement name is refused" "Name trimming"

living_fixture
delta <<'EOF'
## ADDED Requirements

### Requirement: Name length
The system SHALL cap names.

#### Scenario: [onboarding/trim] Reused ID
- **WHEN** a
- **THEN** b
EOF
refused "merge: ADDED scenario ID already in the living spec is refused" "onboarding/trim"

living_fixture
delta <<'EOF'
## MODIFIED Requirements

### Requirement: Name trimming
The system SHALL trim names.

#### Scenario: [onboarding/empty-name] Stolen ID
- **WHEN** a
- **THEN** b
EOF
refused "merge: duplicate ID introduced by MODIFIED is refused" "onboarding/empty-name"

living_fixture
delta <<'EOF'
## ADDED Requirements

### Requirement: Name length
The system SHALL cap names.

#### Scenario: [billing/too-long] Wrong capability
- **WHEN** a
- **THEN** b
EOF
refused "merge: scenario ID whose capability prefix differs from its spec is refused" "billing/too-long"

living_fixture
delta <<'EOF'
## MODIFIED Requirements

### Requirement: Name trimming
The system SHALL trim names.

#### Scenario: [billing/trim] Wrong capability via MODIFIED
- **WHEN** a
- **THEN** b
EOF
refused "merge: MODIFIED introducing a foreign capability prefix is refused" "billing/trim"

living_fixture
delta <<'EOF'
## ADDED Requirements

### Requirement: Name length
The system SHALL cap names.

#### Scenario: Cap
ID: onboarding/empty-name
- **WHEN** a
- **THEN** b
EOF
refused "merge: duplicate ID in the ID: line form is refused" "onboarding/empty-name"

# a bad delta in one capability stops a good delta in another
living_fixture
delta <<'EOF'
## REMOVED Requirements

### Requirement: Ghost requirement
**Reason**: x.
**Migration**: none.
EOF
mkdir -p "$root/change/specs/billing"
cat > "$root/change/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Invoice totals
The system SHALL total invoices.

#### Scenario: [billing/sum] Sum of lines
- **WHEN** a
- **THEN** b
EOF
refused "merge: a refusal in one capability writes nothing for another" "Ghost requirement"
check "merge: refused merge leaves no new capability file" 'rc_eq 1 && [ ! -e "$root/living/billing" ]'

# ---- fix pass 1: a created capability gets a Purpose that passes openspec strict validation ----
# Contract: the Purpose body is the delta's own `## Purpose` section when it has one (verbatim);
# otherwise a generated sentence of at least 50 characters that names the capability.
# A living capability's Purpose is never touched. `merge` and `effective --out` stay byte-identical.
purpose_of() { awk '/^## Purpose[[:space:]]*$/{f=1;next} /^## /{f=0} f' "$1" | tr -s '[:space:]' ' ' | sed 's/^ //;s/ $//'; }
purpose_len() { purpose_of "$1" | wc -c; }

living_fixture
mkdir -p "$root/change/specs/billing" "$root/change/specs/invoicing"
cat > "$root/change/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Invoice totals
The system SHALL total invoices.

#### Scenario: [billing/sum] Sum of lines
- **WHEN** an invoice has lines
- **THEN** the total is their sum
EOF
cat > "$root/change/specs/invoicing/spec.md" <<'EOF'
## Purpose
Lets customers receive itemised invoices for every completed order placed.

## ADDED Requirements

### Requirement: Invoice delivery
The system SHALL email invoices.

#### Scenario: [invoicing/email] Invoice emailed
- **WHEN** an order completes
- **THEN** an invoice is emailed
EOF
cp -r "$root/living" "$root/living-p"
run effective --living living --change change --out eff-p
check "purpose: effective --out exits 0 for created capabilities" 'rc_eq 0'
run merge --living living-p --change change
check "purpose: merge exits 0 for created capabilities" 'rc_eq 0'
check "purpose: a created capability without a delta Purpose gets 50+ characters (effective --out)" '[ "$(purpose_len "$root/eff-p/billing/spec.md")" -ge 50 ]'
check "purpose: a created capability without a delta Purpose gets 50+ characters (merge)" '[ "$(purpose_len "$root/living-p/billing/spec.md")" -ge 50 ]'
check "purpose: the generated Purpose names the capability" 'purpose_of "$root/living-p/billing/spec.md" | grep -qi billing'
check "purpose: the generated Purpose is not the TBD placeholder" '! purpose_of "$root/living-p/billing/spec.md" | grep -qx TBD'
check "purpose: a delta's own Purpose section is used verbatim" '[ "$(purpose_of "$root/living-p/invoicing/spec.md")" = "Lets customers receive itemised invoices for every completed order placed." ]'
check "purpose: the delta Purpose is not duplicated or left as a stray section" '[ "$(grep -c "^## Purpose" "$root/living-p/invoicing/spec.md")" -eq 1 ]'
check "purpose: merge and effective --out stay byte-identical" 'diff -r "$root/eff-p" "$root/living-p" >/dev/null'
check "purpose: an existing capability keeps its Purpose" '[ "$(purpose_of "$root/living-p/onboarding/spec.md")" = "Onboarding." ]'

# ---- fix pass 2: effective applies several active changes at once ----
# Contract: `effective --living DIR --change DIR [DIR ...] [--out DIR]`. The change folders are applied
# in the order given, each against the result of the one before, so a later change can modify what an
# earlier one added. Any refusal under the single-change rules (duplicate requirement name, duplicate
# scenario ID, missing MODIFIED/REMOVED/RENAMED target, foreign ID prefix) refuses the whole call:
# exit 1, the offender named, nothing written. A single --change behaves as before.
two_changes() {
  living_fixture
  mkdir -p "$root/c1/specs/onboarding" "$root/c1/specs/billing" "$root/c2/specs/onboarding" "$root/c2/specs/billing"
  cat > "$root/c1/specs/onboarding/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Name length
The system SHALL cap names at 80 characters.

#### Scenario: [onboarding/too-long] Name too long
- **WHEN** the name exceeds 80 characters
- **THEN** the form is rejected
EOF
  cat > "$root/c1/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Invoice totals
The system SHALL total invoices.

#### Scenario: [billing/sum] Sum of lines
- **WHEN** an invoice has lines
- **THEN** the total is their sum
EOF
  cat > "$root/c2/specs/onboarding/spec.md" <<'EOF'
## MODIFIED Requirements

### Requirement: Name length
The system SHALL cap names at 60 characters (C2-BODY).

#### Scenario: [onboarding/too-long] Name too long
- **WHEN** the name exceeds 60 characters
- **THEN** the form is rejected
EOF
  cat > "$root/c2/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Refunds
The system SHALL refund invoices.

#### Scenario: [billing/refund] Refund issued
- **WHEN** an invoice is refunded
- **THEN** the amount is returned
EOF
}
multi_refused() { # description, offender... : effective with the changes in $changes refuses, names offenders, writes nothing
  local desc="$1"; shift; local o ok=1
  rm -rf "$root/eff-m"
  run effective --living living --change $changes --out eff-m
  rc_eq 1 || ok=0
  for o in "$@"; do has "$o" || ok=0; done
  [ ! -e "$root/eff-m" ] || ok=0
  if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "ok   $desc"; else fail=$((fail + 1)); echo "FAIL $desc (rc=$rc)"; fi
}

two_changes
before=$(tree_hash "$root/living")
run effective --living living --change c1 c2 --out eff-m
check "multi: two changes in order exit 0" 'rc_eq 0'
check "multi: the living spec is untouched" '[ "$(tree_hash "$root/living")" = "$before" ]'
check "multi: a later change modifies what an earlier one added" 'grep -q "C2-BODY" "$root/eff-m/onboarding/spec.md" && ! grep -q "cap names at 80" "$root/eff-m/onboarding/spec.md"'
check "multi: both changes land in a capability both create" 'grep -q "billing/sum" "$root/eff-m/billing/spec.md" && grep -q "billing/refund" "$root/eff-m/billing/spec.md"'
check "multi: the living capability's other requirements are kept" 'grep -q "onboarding/empty-name" "$root/eff-m/onboarding/spec.md"'
run effective --living living --change c1 c2
check "multi: stdout form includes both changes" 'rc_eq 0 && has C2-BODY && has billing/refund && has billing/sum'
run effective --living living --change c1
check "multi: a single --change still works" 'rc_eq 0 && has "cap names at 80"'
changes="c2 c1"; multi_refused "multi: the order matters, a modify before its add is refused" "Name length"
changes="c1 c1"; multi_refused "multi: the same change twice is refused as duplicates" "Name length"

# a spec effective for every active change lets check pass before the archive commit
two_changes
run effective --living living --change c1 c2 --out eff-m
src "$root/tests/a.txt" onboarding/empty-name#a onboarding/trim#b onboarding/banner#c onboarding/too-long#d billing/sum#e billing/refund#f
junit "$root/reports/j.xml" "onboarding/empty-name#a t|pass" "onboarding/trim#b t|pass" "onboarding/banner#c t|pass" "onboarding/too-long#d t|pass" "billing/sum#e t|pass" "billing/refund#f t|pass"
run check --spec living --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "multi: check against the living spec alone rejects pre-archive tokens" 'rc_eq 1 && has onboarding/too-long'
run check --spec eff-m --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "multi: check against the multi-change effective spec exits 0" 'rc_eq 0'

# conflicts between two active changes
two_changes
cat > "$root/c2/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Invoice totals
The system SHALL total invoices differently.

#### Scenario: [billing/sum-two] Another sum
- **WHEN** a
- **THEN** b
EOF
changes="c1 c2"; multi_refused "multi: two changes adding the same requirement name are refused" "Invoice totals"
two_changes
cat > "$root/c2/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Invoice sums
The system SHALL sum invoices.

#### Scenario: [billing/sum] Same ID, other requirement
- **WHEN** a
- **THEN** b
EOF
changes="c1 c2"; multi_refused "multi: two changes adding the same scenario ID are refused" "billing/sum"
two_changes
cat > "$root/c2/specs/onboarding/spec.md" <<'EOF'
## REMOVED Requirements

### Requirement: Name trimming
**Reason**: x.
**Migration**: none.
EOF
cat > "$root/c1/specs/onboarding/spec.md" <<'EOF'
## REMOVED Requirements

### Requirement: Name trimming
**Reason**: y.
**Migration**: none.
EOF
changes="c1 c2"; multi_refused "multi: two changes removing the same requirement are refused" "Name trimming"
two_changes
cat > "$root/c2/specs/onboarding/spec.md" <<'EOF'
## MODIFIED Requirements

### Requirement: Name trimming
The system SHALL trim names (C2-BODY).

#### Scenario: [onboarding/trim] Whitespace trimmed
- **WHEN** a
- **THEN** b
EOF
cat > "$root/c1/specs/onboarding/spec.md" <<'EOF'
## REMOVED Requirements

### Requirement: Name trimming
**Reason**: y.
**Migration**: none.
EOF
changes="c1 c2"; multi_refused "multi: modifying a requirement an earlier change removed is refused" "Name trimming"

# ---- fix pass 3: check needs a spec to check against ----
# Contract: `check --spec DIR` exits 2 (no evidence) and names DIR when DIR does not exist, and also
# when it exists but holds no scenario (an empty directory, or specs without any `#### Scenario:`).
# Nothing to prove is not proof, so it never reads as "ok: 0 scenarios".
base; run check --spec nonexistent-spec --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: a missing --spec directory exits 2 and names it (sources hold tokens)" 'rc_eq 2 && has nonexistent-spec'
base; : > "$root/tests/a.txt"; run check --spec nonexistent-spec --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: a missing --spec directory exits 2 even when sources hold no tokens" 'rc_eq 2 && has nonexistent-spec && lacks "ok:"'
# fix pass 2 (C5): an existing spec directory with no scenarios is "0 scenarios", not "no evidence".
empty_spec_fixture() { base; rm -rf "$root/spec-e"; mkdir -p "$root/spec-e"; : > "$root/tests/a.txt"; junit "$root/reports/j.xml" "unrelated test|pass"; }
ce() { run check --spec spec-e --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb" "$@"; }
empty_spec_fixture; ce
check "check: an empty --spec directory with no tokens exits 0 as 0 scenarios" 'rc_eq 0 && has "0 scenarios"'
empty_spec_fixture; mkdir -p "$root/spec-e/cap"; printf '# cap Specification\n\n## Requirements\n' > "$root/spec-e/cap/spec.md"; ce
check "check: a --spec directory whose specs hold no scenario exits 0 as 0 scenarios" 'rc_eq 0 && has "0 scenarios"'
empty_spec_fixture; src "$root/tests/a.txt" onboarding/trim#strips; ce
check "check: a source token against an empty --spec directory exits 1 as unknown" 'rc_eq 1 && has_tok onboarding/trim#strips && has "unknown scenario"'
empty_spec_fixture; junit "$root/reports/j.xml" "unrelated test|pass" "onboarding/trim#strips t|fail"; ce
check "check: a failing report token against an empty --spec directory exits 1" 'rc_eq 1 && has_tok onboarding/trim#strips'

# REMOVED delta that deletes a capability's last requirement, then check on the effective spec
living_fixture; rm -rf "$root/eff-r"; : > "$root/tests/a.txt"; junit "$root/reports/j.xml" "unrelated test|pass"
delta <<'EOF'
## REMOVED Requirements

### Requirement: Name validation
**Reason**: x.
**Migration**: none.

### Requirement: Name trimming
**Reason**: x.
**Migration**: none.

### Requirement: Legacy banner
**Reason**: x.
**Migration**: none.
EOF
run effective --living living --change change --out eff-r
check "empty: removing every requirement of a capability still writes the effective tree" 'rc_eq 0 && [ -d "$root/eff-r" ]'
run check --spec eff-r --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "empty: check on the effective spec after removing the last requirement exits 0" 'rc_eq 0 && has "0 scenarios"'

# ---- fix pass 2 (C1): testcases whose status or result attribute says they did not run ----
for attr in status result; do
  for val in notrun not_run not-run skipped suppressed disabled ignored pending NotRun SKIPPED; do
    base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips trims|$attr=$val"; ck
    check "check: testcase $attr=\"$val\" without a <skipped> child exits 1 as skipped" 'rc_eq 1 && has_tok onboarding/trim#strips && has "skipped"'
  done
  base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips trims|$attr=run"; ck
  check "check: testcase $attr=\"run\" passes" 'rc_eq 0'
done
base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit onboarding/trim#one onboarding/trim#two
junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#one a|pass" "onboarding/trim#two b|status=notrun"; ck
check "check: a not-run second test beside a passing one exits 1 naming only it" 'rc_eq 1 && has_tok onboarding/trim#two && lacks_tok onboarding/trim#one'

# ---- fix pass 2 (C2): tokens that appear only in reports are validated too ----
base; junit "$root/reports/j.xml" "${base_pass[@]}" "onboarding/ghost#x g|pass"; ck
check "check: a report-only token naming an unknown scenario exits 1" 'rc_eq 1 && has_tok onboarding/ghost#x && has "unknown scenario"'
for st in fail error skip status=notrun; do
  base; junit "$root/reports/j.xml" "${base_pass[@]}" "onboarding/trim#extra e|$st"; ck
  check "check: a report-only token on a $st testcase exits 1 naming it" 'rc_eq 1 && has_tok onboarding/trim#extra'
done
base; junit "$root/reports/j.xml" "${base_pass[@]}" "onboarding/trim#extra e|pass"; ck
check "check: a report-only token on a passing testcase of a known scenario does not fail" 'rc_eq 0'
base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit; junit "$root/reports/j.xml" "${base_pass[@]}" "onboarding/trim#extra e|pass"; ck
check "check: a report-only passing token never credits a scenario that has no source token" 'rc_eq 1 && has_tok onboarding/trim && lacks "ok:"'

# ---- fix pass 2 (C3): malformed RENAMED sections are refused ----
living_fixture
delta <<'EOF'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
EOF
refused "merge: RENAMED FROM with no TO is refused" "Name validation"
living_fixture
delta <<'EOF'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- FROM: `### Requirement: Name trimming`
- TO: `### Requirement: Name checks`
EOF
refused "merge: a second RENAMED FROM before a TO is refused" "Name validation"
living_fixture
delta <<'EOF'
## RENAMED Requirements
- TO: `### Requirement: Name checks`
EOF
refused "merge: RENAMED TO with no FROM is refused" "Name checks"
living_fixture
delta <<'EOF'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
- TO: `### Requirement: Name checks again`
EOF
refused "merge: a RENAMED TO following a completed pair is refused" "Name checks again"

# ---- fix pass 2 (C4): effective with zero changes, or a missing living directory ----
living_fixture; rm -rf "$root/eff-z"; before=$(tree_hash "$root/living")
run effective --living living --change --out eff-z
check "effective: --change with no folders writes the living spec unchanged" 'rc_eq 0 && diff -r "$root/living" "$root/eff-z" >/dev/null'
run effective --living living --out eff-z2
check "effective: omitting --change writes the living spec unchanged" 'rc_eq 0 && diff -r "$root/living" "$root/eff-z2" >/dev/null'
run effective --living living
check "effective: omitting --change prints the living spec to stdout" 'rc_eq 0 && has "Name validation" && has onboarding/banner'
check "effective: zero changes leave the living spec untouched" '[ "$(tree_hash "$root/living")" = "$before" ]'
new_root; mkdir -p "$root/eff-e"
run effective --living no-such-living --out eff-e
check "effective: a missing --living directory is empty (zero changes, existing --out)" 'rc_eq 0 && [ -d "$root/eff-e" ] && [ -z "$(ls -A "$root/eff-e")" ]'
living_fixture; mkdir -p "$root/change/specs/billing"; rm -rf "$root/eff-e"; mkdir -p "$root/eff-e"
cat > "$root/change/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Invoice totals
The system SHALL total invoices.

#### Scenario: [billing/sum] Sum of lines
- **WHEN** an invoice has lines
- **THEN** the total is their sum
EOF
run effective --living no-such-living --change change/ --out eff-e
check "effective: a missing --living directory still creates an ADDED capability" 'rc_eq 0 && grep -q billing/sum "$root/eff-e/billing/spec.md"'
living_fixture; before=$(tree_hash "$root/living")
run merge --living living
check "merge: omitting --change is still refused" 'rc_eq 2 && [ "$(tree_hash "$root/living")" = "$before" ]'
run merge --living living --change
check "merge: --change with no folder is still refused" 'rc_eq 2 && [ "$(tree_hash "$root/living")" = "$before" ]'
mkdir -p "$root/change2/specs/onboarding"; cp "$root/change/specs/onboarding/spec.md" "$root/change2/specs/onboarding/spec.md" 2>/dev/null
run merge --living living --change change change2
check "merge: two --change folders are still refused" 'rc_eq 2 && [ "$(tree_hash "$root/living")" = "$before" ]'

# ---- fix pass 3 (D4): pending is keyed by change and justified by that change's tasks.md ----
# Contract: coverage.toml `[pending]` table, `<change> = ["cap/slug", ...]`. For each key the change's
# tasks.md is `openspec/changes/<key>/tasks.md` or else `openspec/changes/archive/<key>/tasks.md`; every
# pending ID must be a scenario in --spec and sit on the `Scenarios:` line of a layer section
# (`## :<layer>`) that is not the first one. The flat `pending` array and the `--pending` flag are gone.
pcfg() { printf '[pending]\n%s\n' "$1" > "$root/coverage.toml"; }
ckc() { run check --config coverage.toml --spec spec --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb" "$@"; }
notrim_fixture() { base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}"; }
# two_layer_tasks CHANGE-DIR-RELATIVE-TO-ROOT : backend (first) then frontend (later) layer
two_layer_tasks() {
  mkdir -p "$root/$1"
  cat > "$root/$1/tasks.md" <<'TASKS'
# Tasks

## :backend
Scenarios: onboarding/empty-name, onboarding/long-name
- [ ] 1.1 validate names

## :frontend
Scenarios: `onboarding/trim`
- [ ] 2.1 trim in the form
TASKS
}
notrim_fixture; : > "$root/coverage.toml"; ckc
check "pending: with no pending config a scenario without a token still fails" 'rc_eq 1 && has_tok onboarding/trim'
notrim_fixture; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "pending: a scenario in a later layer of its change is exempt without a source token" 'rc_eq 0'
check "pending: the pass line counts pending scenarios separately" 'rc_eq 0 && has "ok: 3 scenarios (1 pending)"'
notrim_fixture; mkdir -p "$root/openspec/changes/feat-x"
printf '# Tasks\n\n## :backend\nScenarios: onboarding/empty-name\n\n## :ui\nScenarios: `onboarding/long-name` `onboarding/trim`\n' > "$root/openspec/changes/feat-x/tasks.md"
pcfg 'feat-x = ["onboarding/long-name", "onboarding/trim"]'; ckc
check "pending: space-separated backticked Scenarios IDs in a later layer are accepted" 'rc_eq 0 && has "(2 pending)"'
notrim_fixture; mkdir -p "$root/openspec/changes/feat-x"
printf '# Tasks\n\n## :backend\nScenarios: onboarding/empty-name\n\n## :ui\nScenarios: onboarding/long-name\n\n## :docs\nScenarios: onboarding/trim\n' > "$root/openspec/changes/feat-x/tasks.md"
pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "pending: an ID in the third layer counts as a later layer" 'rc_eq 0 && has "(1 pending)"'
notrim_fixture; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = ["onboarding/long-name"]'; ckc
check "pending: an ID listed only in the first layer is refused" 'rc_eq 1 && has onboarding/long-name && has "pending scenario not assigned to a later layer of feat-x"'
notrim_fixture; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = ["onboarding/empty-name"]'; ckc
check "pending: a first-layer ID that also has a token is still refused" 'rc_eq 1 && has "not assigned to a later layer of feat-x"'
notrim_fixture; mkdir -p "$root/openspec/changes/feat-x"; printf '# Tasks\n\n## :backend\n- [ ] 1.1 everything\n' > "$root/openspec/changes/feat-x/tasks.md"
pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "pending: a single-layer tasks.md without Scenarios: lines refuses the exemption" 'rc_eq 1 && has onboarding/trim && has "not assigned to a later layer of feat-x"'
notrim_fixture; mkdir -p "$root/openspec/changes/feat-x"; printf '# Tasks\n\n## :backend\nScenarios: onboarding/empty-name, onboarding/trim\n' > "$root/openspec/changes/feat-x/tasks.md"
pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "pending: an ID on the only layer's Scenarios: line is refused" 'rc_eq 1 && has "not assigned to a later layer of feat-x"'
notrim_fixture; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = ["onboarding/ghost"]'; ckc
check "pending: a pending ID that is not in the spec exits 1" 'rc_eq 1 && has onboarding/ghost && has "pending scenario not in spec"'
notrim_fixture; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "pending: a key with no change folder exits 1 naming it" 'rc_eq 1 && has "pending change not found: feat-x"'
notrim_fixture; two_layer_tasks openspec/changes/archive/feat-x; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "pending: tasks.md is found under openspec/changes/archive/<key>" 'rc_eq 0 && has "(1 pending)"'
notrim_fixture; two_layer_tasks openspec/changes/feat-x; mkdir -p "$root/openspec/changes/archive/feat-x"
printf '# Tasks\n\n## :backend\nScenarios: onboarding/trim\n' > "$root/openspec/changes/archive/feat-x/tasks.md"
pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "pending: the active change folder wins over an archived one of the same name" 'rc_eq 0'
notrim_fixture; two_layer_tasks openspec/changes/feat-x; mkdir -p "$root/other/openspec/changes/feat-x"; pcfg 'feat-y = ["onboarding/trim"]'; ckc
check "pending: a key does not borrow another change's tasks.md" 'rc_eq 1 && has "pending change not found: feat-y"'
# two keys, two changes, each validated against its own tasks.md
two_keys_fixture() {
  base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank; junit "$root/reports/j.xml" "${base_pass[0]}"
  mkdir -p "$root/openspec/changes/feat-x" "$root/openspec/changes/feat-y"
  printf '# Tasks\n\n## :backend\nScenarios: onboarding/empty-name\n\n## :ui\nScenarios: onboarding/trim\n' > "$root/openspec/changes/feat-x/tasks.md"
  printf '# Tasks\n\n## :backend\nScenarios: onboarding/empty-name\n\n## :ui\nScenarios: onboarding/long-name\n' > "$root/openspec/changes/feat-y/tasks.md"
}
two_keys_fixture; pcfg 'feat-x = ["onboarding/trim"]
feat-y = ["onboarding/long-name"]'; ckc
check "pending: two keys for two changes both validated and counted" 'rc_eq 0 && has "ok: 3 scenarios (2 pending)"'
two_keys_fixture; pcfg 'feat-x = ["onboarding/trim"]
feat-y = ["onboarding/trim"]'; ckc
check "pending: an ID valid for one change is refused under the other key" 'rc_eq 1 && has "not assigned to a later layer of feat-y" && lacks "of feat-x"'
two_keys_fixture; pcfg 'feat-x = ["onboarding/trim"]
feat-y = ["onboarding/long-name"]
feat-z = ["onboarding/long-name"]'; ckc
check "pending: one missing change among several keys exits 1 naming it" 'rc_eq 1 && has "pending change not found: feat-z"'
notrim_fixture; printf 'pending = ["onboarding/trim"]\n' > "$root/coverage.toml"; ckc
check "pending: a flat pending array is refused as malformed config" 'rc_eq 2 && has pending'
notrim_fixture; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = "onboarding/trim"'; ckc
check "pending: a key whose value is not a list is refused as malformed config" 'rc_eq 2 && has feat-x'
notrim_fixture; two_layer_tasks openspec/changes/feat-x; : > "$root/coverage.toml"
run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb" --pending onboarding/trim
check "pending: the --pending flag is removed (exit 2, nothing exempted)" 'rc_eq 2 && lacks "ok:"'
base; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = ["onboarding/trim"]'; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips trims|fail"; ckc
check "pending: a pending scenario that has a source token is checked (failing test exits 1)" 'rc_eq 1 && has_tok onboarding/trim#strips'
base; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = ["onboarding/trim"]'; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}"; ckc
check "pending: a pending scenario whose source token has no testcase exits 1" 'rc_eq 1 && has_tok onboarding/trim#strips'
base; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "pending: a pending scenario that has a passing token still passes" 'rc_eq 0 && has "(1 pending)"'

# ---- fix pass 2 (C7): reports and sources must be relative and stay inside the working directory ----
base; ck
check "path safety: baseline relative paths exit 0" 'rc_eq 0'
base; run check --spec spec --sources 'tests/*.txt' --reports "$root/reports/j.xml" --not-before "$nb"
check "path safety: an absolute --reports entry exits 2 naming it" 'rc_eq 2 && has "$root/reports/j.xml"'
base; run check --spec spec --sources 'tests/*.txt' --reports reports/../reports/j.xml --not-before "$nb"
check "path safety: a --reports entry with a .. component exits 2 naming it" 'rc_eq 2 && has "reports/../reports/j.xml"'
base; run check --spec spec --sources "$root/tests/*.txt" --reports reports/j.xml --not-before "$nb"
check "path safety: an absolute --sources entry exits 2 naming it" 'rc_eq 2 && has "$root/tests/*.txt"'
base; run check --spec spec --sources 'tests/../tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "path safety: a --sources entry with a .. component exits 2 naming it" 'rc_eq 2 && has "tests/../tests/*.txt"'
base; printf 'reports = ["%s/reports/j.xml"]\nsources = ["tests/*.txt"]\n' "$root" > "$root/coverage.toml"
run check --config coverage.toml --spec spec --not-before "$nb"
check "path safety: an absolute reports entry in the config exits 2 naming it" 'rc_eq 2 && has "$root/reports/j.xml"'
base; printf 'reports = ["reports/j.xml"]\nsources = ["../tests/*.txt"]\n' > "$root/coverage.toml"
run check --config coverage.toml --spec spec --not-before "$nb"
check "path safety: a .. sources entry in the config exits 2 naming it" 'rc_eq 2 && has "../tests/*.txt"'
base; junit "$work/outside-$n.xml" "${base_pass[@]}"; ln -s "$work/outside-$n.xml" "$root/reports/link.xml"
run check --spec spec --sources 'tests/*.txt' --reports reports/link.xml --not-before "$nb"
check "path safety: a report symlinked outside the working directory exits 2 naming it" 'rc_eq 2 && has reports/link.xml'
base; ln -s j.xml "$root/reports/inside.xml"
run check --spec spec --sources 'tests/*.txt' --reports reports/inside.xml --not-before "$nb"
check "path safety: a report symlinked within the working directory exits 2 naming it (MM1)" 'rc_eq 2 && has reports/inside.xml'

# ---- fix pass 3 (D1): status and result attributes are checked independently ----
# Contract: a present attribute passes only when its value (any case) is one of run ran executed pass
# passed success succeeded ok completed. Not-run values report "matching testcase skipped"; fail, failed,
# failure "matching testcase failed"; error, errored, broken "matching testcase errored"; anything else
# "matching testcase not passing (<attr>=<value>)". All exit 1, report-only tokens included.
attrcase() { # "attrs": a testcase for onboarding/trim#strips carrying those attributes, beside two passing ones
  base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}"
  sed -i "s|</testsuite>|<testcase classname=\"c\" name=\"onboarding/trim#strips trims\" $1 time=\"0.1\"/></testsuite>|" "$root/reports/j.xml"
  ck
}
attrcase 'status="run" result="skipped"'
check "attrs: status=run with result=skipped exits 1 as skipped" 'rc_eq 1 && has_tok onboarding/trim#strips && has "matching testcase skipped"'
attrcase 'status="skipped" result="run"'
check "attrs: status=skipped with result=run exits 1 as skipped (neither takes precedence)" 'rc_eq 1 && has "matching testcase skipped"'
attrcase 'result="failed"'
check "attrs: result=failed alone exits 1 as failed" 'rc_eq 1 && has_tok onboarding/trim#strips && has "matching testcase failed"'
attrcase 'status="error"'
check "attrs: status=error alone exits 1 as errored" 'rc_eq 1 && has_tok onboarding/trim#strips && has "matching testcase errored"'
attrcase 'status="passed" result="passed"'
check "attrs: status=passed with result=passed passes" 'rc_eq 0'
attrcase 'status="passed" result="failure"'
check "attrs: status=passed with result=failure exits 1 as failed" 'rc_eq 1 && has "matching testcase failed"'
attrcase 'status="weird"'
check "attrs: an unknown status value exits 1 as not passing" 'rc_eq 1 && has "matching testcase not passing (status=weird)"'
attrcase 'result="weird"'
check "attrs: an unknown result value exits 1 as not passing" 'rc_eq 1 && has "matching testcase not passing (result=weird)"'
attrcase 'status="run" result="weird"'
check "attrs: status=run does not excuse an unknown result" 'rc_eq 1 && has "not passing (result=weird)"'
for attr in status result; do
  for val in run ran executed pass passed success succeeded ok completed PASSED Ok; do
    attrcase "$attr=\"$val\""
    check "attrs: $attr=\"$val\" passes" 'rc_eq 0'
  done
  for val in fail failed failure FAILED; do
    attrcase "$attr=\"$val\""
    check "attrs: $attr=\"$val\" exits 1 as failed" 'rc_eq 1 && has "matching testcase failed"'
  done
  for val in error errored broken ERROR; do
    attrcase "$attr=\"$val\""
    check "attrs: $attr=\"$val\" exits 1 as errored" 'rc_eq 1 && has "matching testcase errored"'
  done
  for val in notrun pending SKIPPED; do
    attrcase "$attr=\"$val\""
    check "attrs: $attr=\"$val\" exits 1 as skipped" 'rc_eq 1 && has "matching testcase skipped"'
  done
done
base; junit "$root/reports/j.xml" "${base_pass[@]}"
sed -i "s|</testsuite>|<testcase classname=\"c\" name=\"onboarding/trim#extra e\" status=\"failed\" time=\"0.1\"/></testsuite>|" "$root/reports/j.xml"; ck
check "attrs: a report-only token with status=failed exits 1" 'rc_eq 1 && has_tok onboarding/trim#extra'
base; junit "$root/reports/j.xml" "${base_pass[@]}"
sed -i "s|</testsuite>|<testcase classname=\"c\" name=\"onboarding/trim#extra e\" result=\"weird\" time=\"0.1\"/></testsuite>|" "$root/reports/j.xml"; ck
check "attrs: a report-only token with an unknown result exits 1" 'rc_eq 1 && has_tok onboarding/trim#extra && has "not passing (result=weird)"'

# ---- fix pass 3 (D2): a RENAMED section holds only FROM and TO entries ----
living_fixture
delta <<'EOF2'
## RENAMED Requirements
- FROM: Name validation
- TO: `### Requirement: Name checks`
EOF2
refused "renamed: a FROM without the ### Requirement: part is refused" "FROM: Name validation"
living_fixture
delta <<'EOF2'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: Name checks
EOF2
refused "renamed: a TO without the ### Requirement: part is refused" "TO: Name checks"
living_fixture
delta <<'EOF2'
## RENAMED Requirements
These requirements were renamed for clarity.
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
EOF2
refused "renamed: stray prose before a valid pair is refused" "These requirements were renamed for clarity."
living_fixture
delta <<'EOF2'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`

Renamed because the old name was vague.
EOF2
refused "renamed: stray prose after a valid pair is refused" "Renamed because the old name was vague."
living_fixture
delta <<'EOF2'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- NOTE: also touched the wording
- TO: `### Requirement: Name checks`
EOF2
refused "renamed: an unrecognised bullet between FROM and TO is refused" "NOTE: also touched the wording"

# ---- fix pass 3 (D3): effective --out always creates the directory ----
new_root; rm -rf "$root/eff-d3"
run effective --living no-such-living --out eff-d3
check "effective: --out is created (empty) when the living dir is missing and there are no changes" 'rc_eq 0 && [ -d "$root/eff-d3" ] && [ -z "$(ls -A "$root/eff-d3")" ]'
: > "$root/tests/a.txt"; junit "$root/reports/j.xml" "unrelated test|pass"
run check --spec eff-d3 --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: --spec on that empty effective directory exits 0 as 0 scenarios" 'rc_eq 0 && has "0 scenarios"'
new_root; mkdir -p "$root/living-empty"; rm -rf "$root/eff-d3b"
run effective --living living-empty --out eff-d3b
check "effective: --out is created (empty) when the living dir exists with no specs" 'rc_eq 0 && [ -d "$root/eff-d3b" ] && [ -z "$(ls -A "$root/eff-d3b")" ]'
: > "$root/tests/a.txt"; junit "$root/reports/j.xml" "unrelated test|pass"
run check --spec eff-d3b --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: --spec on the effective directory of an empty living dir exits 0 as 0 scenarios" 'rc_eq 0 && has "0 scenarios"'
new_root; mkdir -p "$root/change-empty/specs"; rm -rf "$root/eff-d3c"
run effective --living no-such-living --change change-empty --out eff-d3c
check "effective: --out is created when a change folder holds no capability deltas" 'rc_eq 0 && [ -d "$root/eff-d3c" ]'

# ---- fix pass 3 (D5): clean deletes the declared reports before a test run ----
# Contract: `clean --config FILE` or `clean --reports PATH...`. Paths are validated as check validates them
# (relative, no .., inside the working directory after symlinks) and a directory is refused too; any refusal
# exits 2, names the path and deletes nothing. Missing files are fine. Exit 0 prints the removed paths.
# fix pass 6 (J1): an existing report must parse as XML with a testsuites/testsuite root, so these fixtures are minimal JUnit.
valid_xml() { printf '<testsuites/>\n' > "$1"; }
clean_fixture() { new_root; valid_xml "$root/reports/a.xml"; valid_xml "$root/reports/b.xml"; valid_xml "$root/reports/keep.xml"; }
clean_refused() { # description, offender : exit 2, offender named, no report deleted, no usage error
  local desc="$1" off="$2" ok=1 f
  rc_eq 2 || ok=0; has "$off" || ok=0; lacks "invalid choice" || ok=0
  for f in a b keep; do [ -e "$root/reports/$f.xml" ] || ok=0; done
  if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "ok   $desc"; else fail=$((fail + 1)); echo "FAIL $desc (rc=$rc)"; fi
}
clean_fixture; run clean --reports reports/a.xml reports/b.xml
check "clean: --reports removes the listed files and exits 0" 'rc_eq 0 && [ ! -e "$root/reports/a.xml" ] && [ ! -e "$root/reports/b.xml" ]'
check "clean: an unlisted sibling report survives" '[ -e "$root/reports/keep.xml" ]'
check "clean: the output names the removed paths" 'has reports/a.xml && has reports/b.xml && lacks reports/keep.xml'
clean_fixture; printf 'reports = ["reports/a.xml", "reports/b.xml"]\nsources = ["tests/*.txt"]\n' > "$root/coverage.toml"; run clean --config coverage.toml
check "clean: --config removes the config's reports and exits 0" 'rc_eq 0 && [ ! -e "$root/reports/a.xml" ] && [ ! -e "$root/reports/b.xml" ] && [ -e "$root/reports/keep.xml" ]'
clean_fixture; run clean --reports reports/a.xml reports/never-ran.xml
check "clean: a missing file is not an error and the present one is removed" 'rc_eq 0 && [ ! -e "$root/reports/a.xml" ]'
clean_fixture; run clean --reports reports/never-ran.xml reports/also-missing.xml
check "clean: only missing files exits 0" 'rc_eq 0 && [ -e "$root/reports/keep.xml" ]'
clean_fixture; run clean --reports reports/a.xml "$root/reports/b.xml"
clean_refused "clean: an absolute path is refused, naming it, deleting nothing (even the valid one)" "$root/reports/b.xml"
clean_fixture; run clean --reports reports/a.xml reports/../reports/b.xml
clean_refused "clean: a path with a .. component is refused, naming it, deleting nothing" "reports/../reports/b.xml"
clean_fixture; valid_xml "$work/outside-clean-$n.xml"; ln -s "$work/outside-clean-$n.xml" "$root/reports/link.xml"; run clean --reports reports/a.xml reports/link.xml
clean_refused "clean: a symlink escaping the working directory is refused, naming it, deleting nothing" "reports/link.xml"
check "clean: the escaped target and the link both survive" '[ -e "$work/outside-clean-$n.xml" ] && [ -L "$root/reports/link.xml" ]'
clean_fixture; mkdir -p "$root/reports/sub"; : > "$root/reports/sub/inner.xml"; run clean --reports reports/a.xml reports/sub
clean_refused "clean: an existing directory is refused, naming it, deleting nothing" "reports/sub"
check "clean: a refused directory keeps its contents" '[ -e "$root/reports/sub/inner.xml" ]'
clean_fixture; printf 'reports = ["reports/a.xml", "/etc/hostname-x.xml"]\n' > "$root/coverage.toml"; run clean --config coverage.toml
clean_refused "clean: an absolute path in the config is refused, naming it, deleting nothing" "/etc/hostname-x.xml"
clean_fixture; printf 'reports = ["reports/a.xml", "../b.xml"]\n' > "$root/coverage.toml"; run clean --config coverage.toml
clean_refused "clean: a .. path in the config is refused, naming it, deleting nothing" "../b.xml"

# ---- fix pass 4 (E1): a blank status or result attribute is not passing ----
# Contract: a present but empty or whitespace-only attribute exits 1 as "matching testcase not passing (<attr>=)"
# (the value shown empty). An absent attribute is still fine.
attrcase 'status="run" result=" "'
check "blank: result=\" \" beside status=run exits 1 as not passing (result=)" 'rc_eq 1 && has_tok onboarding/trim#strips && has "matching testcase not passing (result=)"'
attrcase 'result=""'
check "blank: result=\"\" alone exits 1 as not passing (result=)" 'rc_eq 1 && has "matching testcase not passing (result=)"'
attrcase 'status=""'
check "blank: status=\"\" alone exits 1 as not passing (status=)" 'rc_eq 1 && has "matching testcase not passing (status=)"'
attrcase 'status="   "'
check "blank: a whitespace-only status exits 1 as not passing (status=)" 'rc_eq 1 && has "matching testcase not passing (status=)"'
attrcase 'status="passed"'
check "blank: guard, an absent result beside a passing status still passes" 'rc_eq 0'

# ---- fix pass 4 (E2): pending only while the scenario's layer is outstanding ----
# Contract: the change's sprint-contract.md (same folder as its tasks.md, active or archived) with a
# `## :<layer>` section holding an `Evaluated at:` line means that layer is evaluated, and a pending ID
# assigned to it is refused: "pending scenario's layer :<layer> of <key> already evaluated". A missing
# contract, or one without that layer's section or line, leaves the layer outstanding.
pend_fixture() { notrim_fixture; two_layer_tasks "$1"; pcfg 'feat-x = ["onboarding/trim"]'; }
pend_fixture openspec/changes/feat-x
printf '# Sprint contract\n\n## :backend\nEvaluated at: abc1234\n' > "$root/openspec/changes/feat-x/sprint-contract.md"; ckc
check "evaluated: guard, a contract without the pending ID's layer section keeps it outstanding" 'rc_eq 0 && has "(1 pending)"'
pend_fixture openspec/changes/feat-x
printf '# Sprint contract\n\n## :backend\nEvaluated at: abc1234\n\n## :frontend\nContract text only.\n' > "$root/openspec/changes/feat-x/sprint-contract.md"; ckc
check "evaluated: guard, a layer section without an Evaluated at: line keeps it outstanding" 'rc_eq 0 && has "(1 pending)"'
pend_fixture openspec/changes/feat-x
printf '# Sprint contract\n\n## :backend\nEvaluated at: abc1234\n\n## :frontend\nEvaluated at: def5678\n' > "$root/openspec/changes/feat-x/sprint-contract.md"; ckc
check "evaluated: a pending ID whose layer has Evaluated at: is refused naming the layer and change" 'rc_eq 1 && has "pending scenario'"'"'s layer :frontend of feat-x already evaluated" && lacks "ok:"'
pend_fixture openspec/changes/feat-x
printf '# Sprint contract\n\n## :frontend\nEvaluated at: def5678\n\n## :backend\nNot yet evaluated.\n' > "$root/openspec/changes/feat-x/sprint-contract.md"; ckc
check "evaluated: only the assigned layer's section counts (frontend evaluated, section first)" 'rc_eq 1 && has "layer :frontend of feat-x already evaluated"'
pend_fixture openspec/changes/feat-x
printf '# Sprint contract\n\n## :backend\nEvaluated at: abc1234\n\n## :frontend\nNot yet.\n\n## :docs\nEvaluated at: 9999999\n' > "$root/openspec/changes/feat-x/sprint-contract.md"; ckc
check "evaluated: an Evaluated at: line in another layer's section does not evaluate this layer" 'rc_eq 0 && has "(1 pending)"'
pend_fixture openspec/changes/archive/feat-x
printf '# Sprint contract\n\n## :backend\nEvaluated at: abc1234\n\n## :frontend\nEvaluated at: def5678\n' > "$root/openspec/changes/archive/feat-x/sprint-contract.md"; ckc
check "evaluated: an archived change with a fully evaluated contract refuses the pending ID" 'rc_eq 1 && has "layer :frontend of feat-x already evaluated"'
pend_fixture openspec/changes/feat-x
printf '# Sprint contract\n\n## :backend\nEvaluated at: abc1234\n\n## :frontend\nEvaluated at: def5678\n' > "$root/openspec/changes/feat-x/sprint-contract.md"
src "$root/tests/a.txt" "${base_tokens[@]}"; junit "$root/reports/j.xml" "${base_pass[@]}"; ckc
check "evaluated: a pending ID with a passing token is refused too once its layer is evaluated" 'rc_eq 1 && has "layer :frontend of feat-x already evaluated"'

# ---- fix pass 4 (E3): no writes or reads through symlinks in the spec trees ----
# Contract: merge (living tree) and effective --out (output tree) refuse, exit 1 naming the path and writing
# nothing, when the living spec directory, a capability directory or spec.md in it, the --out directory or
# anything inside it that would be written, or a change delta's spec.md is a symlink. Targets stay in the
# case's own temp root, and no file they point at is modified.
sym_delta() { delta <<'EOF'
## ADDED Requirements

### Requirement: Name length
The system SHALL cap names at 80 characters.

#### Scenario: [onboarding/too-long] Name too long
- **WHEN** the name exceeds 80 characters
- **THEN** the form is rejected
EOF
}
sym_refused() { # description, offender : effective --out and merge both exit 1, name it, change nothing, create no --out
  local desc="$1" off="$2" before after ok=1
  before=$(tree_hash "$root")
  run effective --living living --change change --out eff-s
  rc_eq 1 || ok=0; has "$off" || ok=0
  [ ! -e "$root/eff-s" ] || ok=0
  after=$(tree_hash "$root"); [ "$before" = "$after" ] || ok=0
  if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "ok   $desc (effective --out)"; else fail=$((fail + 1)); echo "FAIL $desc (effective --out, rc=$rc)"; fi
  ok=1
  mg; rc_eq 1 || ok=0; has "$off" || ok=0
  after=$(tree_hash "$root"); [ "$before" = "$after" ] || ok=0
  if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "ok   $desc (merge)"; else fail=$((fail + 1)); echo "FAIL $desc (merge, rc=$rc)"; fi
}
living_fixture; sym_delta; mkdir -p "$root/ext"
cp "$root/living/onboarding/spec.md" "$root/ext/target.md"; rm "$root/living/onboarding/spec.md"; ln -s ../../ext/target.md "$root/living/onboarding/spec.md"
sym_refused "symlink: a living capability spec.md symlinked is refused" "onboarding/spec.md"
check "symlink: the living spec.md target is unchanged and the link remains" '[ -L "$root/living/onboarding/spec.md" ] && ! grep -q "Name length" "$root/ext/target.md"'
living_fixture; sym_delta; mkdir -p "$root/ext"
mv "$root/living/onboarding" "$root/ext/onboarding"; ln -s ../ext/onboarding "$root/living/onboarding"
sym_refused "symlink: a living capability directory symlinked is refused" "onboarding"
check "symlink: the symlinked capability directory's spec.md is unchanged" '[ -L "$root/living/onboarding" ] && ! grep -q "Name length" "$root/ext/onboarding/spec.md"'
living_fixture; sym_delta; mkdir -p "$root/ext"
mv "$root/living" "$root/ext/living"; ln -s ext/living "$root/living"
sym_refused "symlink: the living spec directory itself symlinked is refused" "living"
check "symlink: the symlinked living tree is unchanged" '[ -L "$root/living" ] && ! grep -q "Name length" "$root/ext/living/onboarding/spec.md"'
living_fixture; sym_delta; mkdir -p "$root/ext"
cp "$root/change/specs/onboarding/spec.md" "$root/ext/delta.md"; rm "$root/change/specs/onboarding/spec.md"; ln -s ../../../ext/delta.md "$root/change/specs/onboarding/spec.md"
sym_refused "symlink: a change delta spec.md symlinked is refused" "onboarding/spec.md"
living_fixture; sym_delta; mkdir -p "$root/ext/outdir"; rm -rf "$root/eff-s"; ln -s ext/outdir "$root/eff-s"
before=$(tree_hash "$root")
run effective --living living --change change --out eff-s
check "symlink: --out existing as a symlink is refused naming it" 'rc_eq 1 && has eff-s'
check "symlink: nothing is written through the --out symlink" '[ -L "$root/eff-s" ] && [ -z "$(ls -A "$root/ext/outdir")" ] && [ "$before" = "$(tree_hash "$root")" ]'
living_fixture; sym_delta; mkdir -p "$root/ext/cap" "$root/eff-s"; ln -s ../ext/cap "$root/eff-s/onboarding"
before=$(tree_hash "$root")
run effective --living living --change change --out eff-s
check "symlink: a symlinked capability directory inside --out is refused naming it" 'rc_eq 1 && has onboarding'
check "symlink: nothing is written through the symlinked --out capability directory" '[ -z "$(ls -A "$root/ext/cap")" ] && [ "$before" = "$(tree_hash "$root")" ]'
living_fixture; sym_delta; mkdir -p "$root/eff-s/onboarding" "$root/ext"; : > "$root/ext/out.md"; ln -s ../../ext/out.md "$root/eff-s/onboarding/spec.md"
before=$(tree_hash "$root")
run effective --living living --change change --out eff-s
check "symlink: a symlinked spec.md inside --out is refused naming it" 'rc_eq 1 && has onboarding/spec.md'
check "symlink: nothing is written through the symlinked --out spec.md" '[ ! -s "$root/ext/out.md" ] && [ "$before" = "$(tree_hash "$root")" ]'

# ---- fix pass 4 (E4): one requirement name is a target only once per delta ----
# Contract: within one capability delta, a requirement name that appears more than once across MODIFIED
# blocks, REMOVED entries and RENAMED FROMs is refused (merge and effective), exit 1, named, nothing written.
living_fixture
delta <<'EOF'
## MODIFIED Requirements

### Requirement: Name trimming
The system SHALL trim outer whitespace (FIRST-BODY).

#### Scenario: [onboarding/trim] Whitespace trimmed
- **WHEN** a
- **THEN** b

### Requirement: Name trimming
The system SHALL trim inner whitespace (SECOND-BODY).

#### Scenario: [onboarding/trim-b] Inner whitespace trimmed
- **WHEN** a
- **THEN** b
EOF
refused "repeat: two MODIFIED blocks for one requirement are refused" "Name trimming"
living_fixture
delta <<'EOF'
## MODIFIED Requirements

### Requirement: Name trimming
The system SHALL trim names (MODIFIED-BODY).

#### Scenario: [onboarding/trim] Whitespace trimmed
- **WHEN** a
- **THEN** b

## REMOVED Requirements

### Requirement: Name trimming
**Reason**: x.
**Migration**: none.
EOF
refused "repeat: a requirement both MODIFIED and REMOVED is refused" "Name trimming"
check "repeat: a requirement both MODIFIED and REMOVED is refused for the repetition, not as a missing target" 'rc_eq 1 && lacks "not found"'
living_fixture
delta <<'EOF'
## REMOVED Requirements

### Requirement: Name trimming
**Reason**: x.
**Migration**: none.

### Requirement: Name trimming
**Reason**: y.
**Migration**: none.
EOF
refused "repeat: the same requirement REMOVED twice is refused" "Name trimming"
check "repeat: the same requirement REMOVED twice is refused for the repetition, not as a missing target" 'rc_eq 1 && lacks "not found"'
living_fixture
delta <<'EOF'
## REMOVED Requirements

### Requirement: Name validation
**Reason**: x.
**Migration**: none.

## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
EOF
refused "repeat: a requirement both REMOVED and RENAMED FROM is refused" "Name validation"
check "repeat: a requirement both REMOVED and RENAMED FROM is refused for the repetition, not as a missing target" 'rc_eq 1 && lacks "not found"'
living_fixture
delta <<'EOF'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks again`
EOF
refused "repeat: the same requirement as RENAMED FROM twice is refused" "Name validation"
check "repeat: the same requirement as RENAMED FROM twice is refused for the repetition, not as a missing target" 'rc_eq 1 && lacks "not found"'
living_fixture
delta <<'EOF'
## MODIFIED Requirements

### Requirement: Name validation
The system SHALL reject blank names (MODIFIED-BODY).

#### Scenario: [onboarding/empty-name] Blank name
- **WHEN** the name is blank
- **THEN** the form is rejected

## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
EOF
refused "repeat: a requirement both MODIFIED and RENAMED FROM is refused" "Name validation"
check "repeat: a requirement both MODIFIED and RENAMED FROM is refused for the repetition, not as a missing target" 'rc_eq 1 && lacks "not found"'


# ---- fix pass 5 (H1): targets are validated against the original living spec, before any mutation ----
# Contract: in one capability delta every MODIFIED, REMOVED and RENAMED-FROM target must exist in the living
# capability as it was before the delta; a RENAMED-TO name must not exist there, must not equal an ADDED
# name and must not be the target of another operation. Violations exit 1, name the requirement, write nothing.
living_fixture
delta <<'EOF'
## REMOVED Requirements

### Requirement: Name checks
**Reason**: x.
**Migration**: none.

## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
EOF
refused "H1: RENAMED A->B then REMOVED B (living has only A) is refused" "Name checks"
living_fixture
delta <<'EOF'
## MODIFIED Requirements

### Requirement: Name checks
The system SHALL check names (MODIFIED-BODY).

#### Scenario: [onboarding/empty-name] Blank name
- **WHEN** the name is blank
- **THEN** the form is rejected

## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
EOF
refused "H1: RENAMED A->B then MODIFIED B is refused" "Name checks"
living_fixture
delta <<'EOF'
## ADDED Requirements

### Requirement: Name checks
The system SHALL add a separate checks requirement.

#### Scenario: [onboarding/checks] Checks added
- **WHEN** a
- **THEN** b

## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
EOF
refused "H1: RENAMED A->B plus ADDED B is refused" "Name checks"
living_fixture
delta <<'EOF'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Legacy banner`
EOF
refused "H1: RENAMED A->B where B already exists in the living spec is refused" "Legacy banner"
living_fixture
delta <<'EOF'
## RENAMED Requirements
- FROM: `### Requirement: Name validation`
- TO: `### Requirement: Name checks`
EOF
mg
check "H1: a plain RENAMED A->B still merges" 'rc_eq 0 && grep -q "Requirement: Name checks" "$root/living/onboarding/spec.md" && ! grep -q "Requirement: Name validation" "$root/living/onboarding/spec.md"'

# ---- fix pass 5 (H2): no symlinked path components for project inputs ----
# Contract: --living, every --change and a relative check --spec are walked component by component from the
# working directory; a symlink anywhere on the way is refused (exit 1 for effective/merge, exit 2 for check),
# naming the path. An absolute --living or --change is refused too. --out may be absolute and outside the
# working directory; its ancestors are not checked, writes go to its real path and the E3 rules still apply.
living_fixture; sym_delta
mkdir -p "$root/ext"; mv "$root/living" "$root/ext/living"; ln -s ext/living "$root/living-holder"
before=$(tree_hash "$root")
run effective --living living-holder --change change
check "H2: effective with a symlinked --living component exits 1 naming it" 'rc_eq 1 && has living-holder'
run merge --living living-holder --change change
check "H2: merge with a symlinked --living component exits 1 naming it" 'rc_eq 1 && has living-holder'
check "H2: the symlinked --living target is unchanged" '[ "$before" = "$(tree_hash "$root")" ] && ! grep -q "Name length" "$root/ext/living/onboarding/spec.md"'
# the case the pass names: `openspec` itself a symlink, openspec/specs a real directory beneath it
living_fixture; sym_delta
mkdir -p "$root/ext"; mv "$root/openspec" "$root/ext/openspec"; ln -s ext/openspec "$root/openspec"
mkdir -p "$root/ext/openspec/specs/onboarding"; cp "$root/living/onboarding/spec.md" "$root/ext/openspec/specs/onboarding/spec.md"
before=$(tree_hash "$root")
run merge --living openspec/specs --change change
check "H2: merge with a symlinked openspec ancestor of --living exits 1 naming it" 'rc_eq 1 && has openspec'
check "H2: the target of the symlinked openspec ancestor is unchanged" '[ "$before" = "$(tree_hash "$root")" ] && ! grep -q "Name length" "$root/ext/openspec/specs/onboarding/spec.md"'
run effective --living openspec/specs --change change --out eff-h2
check "H2: effective with a symlinked openspec ancestor of --living exits 1 and writes nothing" 'rc_eq 1 && has openspec && [ ! -e "$root/eff-h2" ]'
living_fixture; sym_delta
mkdir -p "$root/ext/holder"; mv "$root/change" "$root/ext/holder/change"; ln -s ext/holder "$root/holder"
before=$(tree_hash "$root")
run effective --living living --change holder/change --out eff-h2
check "H2: a --change folder under a symlinked ancestor exits 1 naming it and writes nothing" 'rc_eq 1 && has holder && [ ! -e "$root/eff-h2" ]'
run merge --living living --change holder/change
check "H2: merge with a --change under a symlinked ancestor exits 1 and leaves the living spec alone" 'rc_eq 1 && [ "$before" = "$(tree_hash "$root")" ]'
two_changes; mkdir -p "$root/ext/holder"; mv "$root/c2" "$root/ext/holder/c2"; ln -s ext/holder "$root/holder"; rm -rf "$root/eff-h2"
run effective --living living --change c1 holder/c2 --out eff-h2
check "H2: the second of several --change folders is checked too" 'rc_eq 1 && has holder && [ ! -e "$root/eff-h2" ]'
living_fixture; sym_delta; before=$(tree_hash "$root")
run merge --living "$root/living" --change change
check "H2: an absolute --living is refused naming it (merge)" 'rc_eq 1 && has "$root/living" && [ "$before" = "$(tree_hash "$root")" ]'
living_fixture; sym_delta; before=$(tree_hash "$root")
rm -rf "$root/eff-h2"; run effective --living "$root/living" --change change --out eff-h2
check "H2: an absolute --living is refused naming it (effective)" 'rc_eq 1 && has "$root/living" && [ ! -e "$root/eff-h2" ]'
living_fixture; sym_delta; before=$(tree_hash "$root")
run merge --living living --change "$root/change"
check "H2: an absolute --change is refused naming it (merge)" 'rc_eq 1 && has "$root/change" && [ "$before" = "$(tree_hash "$root")" ]'
living_fixture; sym_delta; before=$(tree_hash "$root")
rm -rf "$root/eff-h2"; run effective --living living --change "$root/change" --out eff-h2
check "H2: an absolute --change is refused naming it (effective)" 'rc_eq 1 && has "$root/change" && [ ! -e "$root/eff-h2" ]'
base; mkdir -p "$root/ext/holder"; mv "$root/spec" "$root/ext/holder/spec"; ln -s ext/holder "$root/holder"
ck --spec holder/spec
check "H2: check with a relative --spec under a symlinked ancestor exits 2 naming it" 'rc_eq 2 && has holder'
living_fixture; sym_delta; abs_out="$work/scratch-out-$n"; rm -rf "$abs_out"
run effective --living living --change change --out "$abs_out"
check "H2: an absolute --out outside the working directory still works" 'rc_eq 0 && grep -q "Name length" "$abs_out/onboarding/spec.md"'
living_fixture; sym_delta; abs_out="$work/scratch-out-$n"; mkdir -p "$abs_out/onboarding" "$root/ext/cap"; ln -s "$root/ext/cap" "$abs_out/onboarding/spec.md"
run effective --living living --change change --out "$abs_out"
check "H2: the E3 symlink rules still apply inside an absolute --out" 'rc_eq 1 && has onboarding/spec.md && [ -L "$abs_out/onboarding/spec.md" ]'
living_fixture; sym_delta; mkdir -p "$work/real-out-$n"; ln -s "$work/real-out-$n" "$work/link-out-$n"
run effective --living living --change change --out "$work/link-out-$n/eff"
check "H2: writes under an absolute --out go to its real path (ancestors are not checked)" 'rc_eq 0 && grep -q "Name length" "$work/real-out-$n/eff/onboarding/spec.md"'

# ---- fix pass 5 (H3): clean checks the report's parent directories ----
# Contract: every component of a report path's parent at or below the working directory must be a real
# directory; otherwise exit 2 naming it, nothing deleted. A final-component symlink is refused too (MM1).
clean_fixture; mkdir -p "$work/outside-h3-$n"; ln -s "$root/reports/keep.xml" "$work/outside-h3-$n/x.xml"; ln -s "$work/outside-h3-$n" "$root/reports/sub"
run clean --reports reports/a.xml reports/sub/x.xml
clean_refused "H3: a report whose parent directory is a symlink is refused, naming it, deleting nothing" "reports/sub"
check "H3: the entry in the symlinked-to directory survives" '[ -L "$work/outside-h3-$n/x.xml" ] && [ -e "$root/reports/keep.xml" ]'
clean_fixture; ln -s "$root/reports/keep.xml" "$root/reports/link.xml"
run clean --reports reports/link.xml
check "H3: a report whose final component is a symlink is refused, naming it (MM1)" 'rc_eq 2 && has reports/link.xml && [ -L "$root/reports/link.xml" ]'
check "H3: the target of the refused link survives" '[ -e "$root/reports/keep.xml" ]'
clean_fixture; mkdir -p "$work/outside-h3b-$n"; ln -s "$work/outside-h3b-$n" "$root/linkdir"
printf 'reports = ["reports/a.xml", "linkdir/y.xml"]\n' > "$root/coverage.toml"; valid_xml "$work/outside-h3b-$n/y.xml"
run clean --config coverage.toml
check "H3: a symlinked parent in the config's reports is refused, deleting nothing" 'rc_eq 2 && has linkdir && [ -e "$root/reports/a.xml" ] && [ -e "$work/outside-h3b-$n/y.xml" ]'

# ---- fix pass 5 (H4): a [pending] key is a change name ----
# Contract: a key must match ^[a-z0-9][a-z0-9-]*$, else exit 2 "malformed pending key" naming it. The
# tasks.md lookup refuses a change directory reached through a symlink (exit 1 naming it).
for badkey in '../../fixtures' 'a/b' '/abs' 'Feat'; do
  notrim_fixture; two_layer_tasks openspec/changes/feat-x; mkdir -p "$root/fixtures"; two_layer_tasks fixtures
  pcfg "\"$badkey\" = [\"onboarding/trim\"]"; ckc
  check "H4: pending key \"$badkey\" exits 2 as a malformed pending key naming it" 'rc_eq 2 && has "malformed pending key" && has "$badkey" && lacks "ok:"'
done
notrim_fixture; two_layer_tasks openspec/changes/feat-x; pcfg 'feat-x = ["onboarding/trim"]
"Bad_Key" = ["onboarding/trim"]'; ckc
check "H4: one malformed key beside a valid one still exits 2" 'rc_eq 2 && has "malformed pending key" && has Bad_Key'
notrim_fixture; mkdir -p "$root/ext" "$root/openspec/changes"; two_layer_tasks ext/feat-x; ln -s ../../ext/feat-x "$root/openspec/changes/feat-x"
pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "H4: a change directory that is a symlink is refused naming it" 'rc_eq 1 && has feat-x && lacks "ok:"'
notrim_fixture; mkdir -p "$root/ext" "$root/openspec/changes/archive"; two_layer_tasks ext/feat-x; ln -s ../../../ext/feat-x "$root/openspec/changes/archive/feat-x"
pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "H4: an archived change directory that is a symlink is refused naming it" 'rc_eq 1 && has feat-x && lacks "ok:"'

# ---- fix pass 5 (H5): repeated --change flags accumulate ----
# Contract: `effective --change a --change b` uses both, the same as `--change a b`.
two_changes; rm -rf "$root/eff-h5a" "$root/eff-h5b"
run effective --living living --change c1 --change c2 --out eff-h5a
check "H5: two repeated --change flags exit 0 and apply both changes in order" 'rc_eq 0 && grep -q "C2-BODY" "$root/eff-h5a/onboarding/spec.md" && grep -q "billing/sum" "$root/eff-h5a/billing/spec.md"'
run effective --living living --change c1 c2 --out eff-h5b
check "H5: repeated --change flags produce the same tree as one flag with two folders" 'rc_eq 0 && [ -d "$root/eff-h5a" ] && diff -r "$root/eff-h5a" "$root/eff-h5b" >/dev/null'
two_changes; run effective --living living --change c1 --change c2
check "H5: repeated --change flags on stdout include both changes" 'rc_eq 0 && has C2-BODY && has billing/refund && has billing/sum'


# ---- fix pass 6 (J1): clean deletes only reports ----
# Contract: before deleting anything (all-or-nothing, exit 2 naming the path) a report path must end in
# `.xml`, have no component starting with `.`, not lie under `openspec/`, and, when the file exists, parse
# as XML whose root element's local name is `testsuites` or `testsuite`. Missing files are fine. `check`
# applies the same path rules (not the content rule) to `reports`.
j1_refused() { # description, offender, survivor-file : clean refuses, names offender, deletes nothing
  local desc="$1" off="$2" surv="$3" ok=1 f
  rc_eq 2 || ok=0; has "$off" || ok=0
  [ -e "$root/$surv" ] || ok=0
  for f in a keep; do [ -e "$root/reports/$f.xml" ] || ok=0; done
  if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "ok   $desc"; else fail=$((fail + 1)); echo "FAIL $desc (rc=$rc)"; fi
}
clean_fixture; mkdir -p "$root/.git"; valid_xml "$root/.git/index"
run clean --reports reports/a.xml .git/index
j1_refused "J1: clean refuses .git/index, naming it, deleting nothing" .git/index .git/index
clean_fixture; mkdir -p "$root/.hidden"; valid_xml "$root/.hidden/r.xml"
run clean --reports reports/a.xml .hidden/r.xml
j1_refused "J1: clean refuses a hidden directory component (.hidden/r.xml)" .hidden/r.xml .hidden/r.xml
clean_fixture; valid_xml "$root/reports/.r.xml"
run clean --reports reports/a.xml reports/.r.xml
j1_refused "J1: clean refuses a hidden file name (reports/.r.xml)" reports/.r.xml reports/.r.xml
clean_fixture; mkdir -p "$root/src"; printf 'print(1)\n' > "$root/src/app.py"
run clean --reports reports/a.xml src/app.py
j1_refused "J1: clean refuses src/app.py (not .xml), the file survives" src/app.py src/app.py
clean_fixture; mkdir -p "$root/openspec/specs/x"; printf '# x\n' > "$root/openspec/specs/x/spec.md"
run clean --reports reports/a.xml openspec/specs/x/spec.md
j1_refused "J1: clean refuses openspec/specs/x/spec.md, the file survives" openspec/specs/x/spec.md openspec/specs/x/spec.md
clean_fixture; mkdir -p "$root/openspec/reports"; valid_xml "$root/openspec/reports/r.xml"
run clean --reports reports/a.xml openspec/reports/r.xml
j1_refused "J1: clean refuses a valid .xml report under openspec/" openspec/reports/r.xml openspec/reports/r.xml
clean_fixture; printf '<notes><n/></notes>\n' > "$root/reports/notes.xml"
run clean --reports reports/a.xml reports/notes.xml
j1_refused "J1: clean refuses an existing .xml whose root is <notes>, the file survives" reports/notes.xml reports/notes.xml
clean_fixture; printf 'this is not xml <<<\n' > "$root/reports/bad.xml"
run clean --reports reports/a.xml reports/bad.xml
j1_refused "J1: clean refuses an existing .xml that does not parse, the file survives" reports/bad.xml reports/bad.xml
clean_fixture; : > "$root/reports/empty.xml"
run clean --reports reports/a.xml reports/empty.xml
j1_refused "J1: clean refuses an empty existing .xml, the file survives" reports/empty.xml reports/empty.xml
clean_fixture; printf '<testsuite name="s"/>\n' > "$root/reports/one.xml"; printf '<?xml version="1.0"?>\n<testsuites><testsuite><testcase name="t"/></testsuite></testsuites>\n' > "$root/reports/real.xml"
run clean --reports reports/one.xml reports/real.xml reports/never-ran.xml
check "J1: clean still removes real JUnit reports (testsuite root, testsuites root) and ignores a missing one" 'rc_eq 0 && [ ! -e "$root/reports/one.xml" ] && [ ! -e "$root/reports/real.xml" ] && [ -e "$root/reports/keep.xml" ]'
clean_fixture; printf 'reports = ["reports/a.xml", "reports/notes.xml"]\n' > "$root/coverage.toml"; printf '<notes/>\n' > "$root/reports/notes.xml"
run clean --config coverage.toml
check "J1: a refused config report deletes none of the others" 'rc_eq 2 && has reports/notes.xml && [ -e "$root/reports/a.xml" ] && [ -e "$root/reports/notes.xml" ]'
# check applies the path rules (not the content rule) to reports
base; mkdir -p "$root/.hidden"; junit "$root/.hidden/r.xml" "${base_pass[@]}"
run check --spec spec --sources 'tests/*.txt' --reports .hidden/r.xml --not-before "$nb"
check "J1: check refuses a report under a hidden directory, exit 2 naming it" 'rc_eq 2 && has .hidden/r.xml && lacks "ok:"'
base; junit "$root/reports/j.txt" "${base_pass[@]}"
run check --spec spec --sources 'tests/*.txt' --reports reports/j.txt --not-before "$nb"
check "J1: check refuses a report that does not end in .xml, exit 2 naming it" 'rc_eq 2 && has reports/j.txt && lacks "ok:"'
base; mkdir -p "$root/openspec/reports"; junit "$root/openspec/reports/j.xml" "${base_pass[@]}"
run check --spec spec --sources 'tests/*.txt' --reports openspec/reports/j.xml --not-before "$nb"
check "J1: check refuses a report under openspec/, exit 2 naming it" 'rc_eq 2 && has openspec/reports/j.xml && lacks "ok:"'
base; junit "$root/reports/.j.xml" "${base_pass[@]}"; printf 'reports = ["reports/.j.xml"]\nsources = ["tests/*.txt"]\n' > "$root/coverage.toml"
run check --config coverage.toml --spec spec --not-before "$nb"
check "J1: check refuses a hidden report named in the config, exit 2 naming it" 'rc_eq 2 && has reports/.j.xml && lacks "ok:"'
base; printf '<notes/>\n' > "$root/reports/j.xml"
run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "J1: a <notes> report is not JUnit evidence (exit 2 as no valid report), not a path refusal" 'rc_eq 2 && has "not a JUnit report" && lacks "relative path"'

# ---- fix pass 6 (J2): namespaced JUnit ----
# Contract: element matching uses local names, so default- or prefix-namespaced testsuites/testsuite/testcase
# and namespaced failure/error/skipped children read exactly like un-namespaced ones.
base; junit "$root/reports/j.xml" "${base_pass[@]}"; sed -i 's|<testsuites>|<testsuites xmlns="urn:example:junit">|' "$root/reports/j.xml"; ck
check "J2: a fully default-namespaced passing report exits 0" 'rc_eq 0'
base
cat > "$root/reports/j.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<j:testsuites xmlns:j="urn:example:junit">
<j:testsuite name="suite">
<j:testcase classname="c" name="onboarding/empty-name#rejects-blank rejects blank"/>
<j:testcase classname="c" name="onboarding/long-name#limit long names"/>
<j:testcase classname="c" name="onboarding/trim#strips trims"/>
</j:testsuite>
</j:testsuites>
XML
ck
check "J2: a fully prefix-namespaced passing report exits 0" 'rc_eq 0'
base; junit "$root/reports/j.xml" "${base_pass[@]}"
sed -i 's|</testsuite>|<n:testcase xmlns:n="urn:example:junit" classname="c" name="onboarding/trim#strips again"><n:failure message="boom">trace</n:failure></n:testcase></testsuite>|' "$root/reports/j.xml"; ck
check "J2: a failing namespaced testcase beside a passing plain one with the same token exits 1 as failed" 'rc_eq 1 && has_tok onboarding/trim#strips && has "failed"'
base; junit "$root/reports/j.xml" "${base_pass[@]}"
sed -i 's|</testsuite>|<n:testcase xmlns:n="urn:example:junit" classname="c" name="onboarding/trim#strips again"><n:error message="boom">trace</n:error></n:testcase></testsuite>|' "$root/reports/j.xml"; ck
check "J2: an errored namespaced testcase beside a passing plain one exits 1 as errored" 'rc_eq 1 && has_tok onboarding/trim#strips && has "errored"'
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}"
sed -i 's|</testsuite>|<testcase classname="c" name="onboarding/trim#strips trims"><s:skipped xmlns:s="urn:example:junit" message="s"/></testcase></testsuite>|' "$root/reports/j.xml"; ck
check "J2: a namespaced <skipped/> child on a plain testcase fails as skipped" 'rc_eq 1 && has_tok onboarding/trim#strips && has "skipped"'
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips trims|skip"; sed -i 's|<testsuites>|<testsuites xmlns="urn:example:junit">|' "$root/reports/j.xml"; ck
check "J2: a fully namespaced report with a <skipped/> child fails as skipped" 'rc_eq 1 && has_tok onboarding/trim#strips && has "skipped"'
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}" "onboarding/trim#strips trims|fail"; sed -i 's|<testsuites>|<testsuites xmlns="urn:example:junit">|' "$root/reports/j.xml"; ck
check "J2: a fully namespaced report with a <failure> child fails as failed" 'rc_eq 1 && has_tok onboarding/trim#strips && has "failed"'

# ---- fix pass 6 (J3): whole IDs on Scenarios: lines ----
# Contract: each entry on a `Scenarios:` line (split on commas and whitespace, backticks removed) must fully
# match [a-z0-9-]+/[a-z0-9-]+; any other entry makes the pending lookup refuse (exit 1 "malformed Scenarios
# entry" naming the entry and the change). A pending ID must equal a whole entry.
j3_tasks() { # entries for the later layer's Scenarios: line
  mkdir -p "$root/openspec/changes/feat-x"
  printf '# Tasks\n\n## :backend\nScenarios: onboarding/empty-name, onboarding/long-name\n\n## :frontend\nScenarios: %s\n' "$1" > "$root/openspec/changes/feat-x/tasks.md"
}
for bad in 'onboarding/trim_extra' 'onboarding/trim.' 'Onboarding/trim'; do
  notrim_fixture; j3_tasks "onboarding/trim $bad"; pcfg 'feat-x = ["onboarding/trim"]'; ckc
  check "J3: Scenarios entry \"$bad\" is refused as malformed, naming it and the change" 'rc_eq 1 && has "malformed Scenarios entry" && has "$bad" && has feat-x && lacks "ok:"'
done
notrim_fixture; j3_tasks 'onboarding/trim_extra'; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "J3: a malformed entry does not leave its prefix as an authorized ID" 'rc_eq 1 && has "malformed Scenarios entry" && lacks "ok:"'
notrim_fixture; j3_tasks 'onboarding/trimmed'; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "J3: Scenarios: a/bc does not authorize a/b" 'rc_eq 1 && has onboarding/trim && has "not assigned to a later layer of feat-x"'
notrim_fixture; j3_tasks '`onboarding/trim`, onboarding/other'; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "J3: comma-separated backticked entries still work" 'rc_eq 0 && has "(1 pending)"'
notrim_fixture; j3_tasks 'onboarding/other   `onboarding/trim`'; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "J3: space-separated backticked entries still work" 'rc_eq 0 && has "(1 pending)"'
notrim_fixture; j3_tasks 'onboarding/trim,onboarding/other'; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "J3: entries separated by a bare comma still work" 'rc_eq 0 && has "(1 pending)"'

# ---- fix pass 7 (M1): check reads only JUnit reports ----
# Contract: a listed report whose root element's local name is not testsuites or testsuite (or that is not
# XML) is not evidence: it is treated like a missing report and named with "not a JUnit report". None valid
# and fresh: exit 2; another report valid: exit 1. Only testcase elements inside a testsuite are read.
m1_fixtures() { printf '<fixtures><testcase name="onboarding/trim#strips fixture"/></fixtures>\n' > "$1"; }
base; m1_fixtures "$root/reports/j.xml"; ck
check "M1: a <fixtures> report as the only report exits 2 naming it as not a JUnit report" 'rc_eq 2 && has reports/j.xml && has "not a JUnit report" && lacks "ok:"'
base; printf 'this is not xml <<<\n' > "$root/reports/j.xml"; ck
check "M1: a report that is not XML as the only report exits 2 naming it as not a JUnit report" 'rc_eq 2 && has reports/j.xml && has "not a JUnit report" && lacks "ok:"'
base; junit "$root/reports/j.xml" "${base_pass[0]}" "${base_pass[1]}"; m1_fixtures "$root/reports/f.xml"
run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml reports/f.xml --not-before "$nb"
check "M1: a <fixtures> report beside a valid report lacking the token exits 1, named, and credits nothing" 'rc_eq 1 && has reports/f.xml && has "not a JUnit report" && has_tok onboarding/trim#strips && lacks "ok:"'
base; junit "$root/reports/j.xml" "${base_pass[@]}"; m1_fixtures "$root/reports/f.xml"
run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml reports/f.xml --not-before "$nb"
check "M1: a <fixtures> report beside a complete valid report still exits 1 (partial set)" 'rc_eq 1 && has reports/f.xml && has "not a JUnit report"'
base; printf 'this is not xml <<<\n' > "$root/reports/f.xml"
run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml reports/f.xml --not-before "$nb"
check "M1: a non-XML report beside a valid report exits 1 naming it as not a JUnit report" 'rc_eq 1 && has reports/f.xml && has "not a JUnit report"'
base
cat > "$root/reports/j.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<testsuites>
<testsuite name="suite">
<testcase classname="c" name="onboarding/empty-name#rejects-blank rejects blank"/>
<testcase classname="c" name="onboarding/long-name#limit long names"/>
</testsuite>
<testcase classname="c" name="onboarding/trim#strips trims"/>
</testsuites>
XML
ck
check "M1: a testcase directly under <testsuites> is not counted" 'rc_eq 1 && has_tok onboarding/trim#strips && lacks "ok:"'
base; junit "$root/reports/j.xml" "${base_pass[@]}"; sed -i 's|<testsuites>|<testsuite name="outer">|; s|</testsuites>|</testsuite>|' "$root/reports/j.xml"; ck
check "M1: a report whose root is <testsuite> (nested suite) is still valid" 'rc_eq 0'

# ---- fix pass 7 (M2): effective --out inside the project has no symlinked component ----
# Contract: when --out resolves at or below the working directory, every component at or below the working
# directory is a real directory or absent, checked before anything is created: exit 1 naming it, nothing
# written. An --out outside the working directory keeps working.
m2_outside() { m2o="$work/outside-m2-$n"; rm -rf "$m2o"; mkdir -p "$m2o"; }
living_fixture; sym_delta; m2_outside; mkdir -p "$root/scratch"; ln -s "$m2o" "$root/scratch/link"
before=$(tree_hash "$root")
run effective --living living --change change --out scratch/link/effective
check "M2: --out through a symlinked parent inside the project is refused naming it" 'rc_eq 1 && has scratch/link'
check "M2: nothing is written through the symlinked --out parent" '[ -L "$root/scratch/link" ] && [ -z "$(ls -A "$m2o")" ] && [ "$before" = "$(tree_hash "$root")" ]'
living_fixture; sym_delta; m2_outside; mkdir -p "$root/scratch"; ln -s "$m2o" "$root/scratch/link"
run effective --living living --change change --out "$root/scratch/link/effective"
check "M2: an absolute --out through a symlinked parent inside the project is refused" 'rc_eq 1 && has scratch/link && [ -z "$(ls -A "$m2o")" ]'
living_fixture; sym_delta; m2_outside; ln -s "$m2o" "$root/outlink"
run effective --living living --change change --out outlink/deep/effective
check "M2: --out through a symlinked top-level component is refused and creates nothing" 'rc_eq 1 && has outlink && [ -z "$(ls -A "$m2o")" ]'
living_fixture; sym_delta; rm -rf "$work/abs-out-m2-$n"
run effective --living living --change change --out "$work/abs-out-m2-$n/effective"
check "M2: an --out at an absolute path outside the working directory still works" 'rc_eq 0 && [ -f "$work/abs-out-m2-$n/effective/onboarding/spec.md" ]'
living_fixture; sym_delta; m2_outside; ln -s "$m2o" "$root/outlink2"
run effective --living living --change change --out "$m2o/effective"
check "M2: an absolute --out outside the working directory is not judged by project links" 'rc_eq 0 && [ -f "$m2o/effective/onboarding/spec.md" ]'
living_fixture; sym_delta; mkdir -p "$root/scratch/real"
run effective --living living --change change --out scratch/real/effective
check "M2: an --out through real directories inside the project still works" 'rc_eq 0 && [ -f "$root/scratch/real/effective/onboarding/spec.md" ]'

# ---- fix pass 7 (M3): sources stay in the checkout ----
# Contract: every path produced by expanding `sources` is relative with no symlinked component; a symlinked
# file or directory reached by a glob is refused (exit 2, named) before any source is read.
m3_outside() { m3o="$work/outside-m3-$n"; rm -rf "$m3o"; mkdir -p "$m3o"; }
base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit onboarding/trim#strips
m3_outside; src "$m3o/x.txt" onboarding/ghost#leak; ln -s "$m3o" "$root/tests/external"
run check --spec spec --sources 'tests/**/*.txt' --reports reports/j.xml --not-before "$nb"
check "M3: a symlinked directory reached by a glob is refused (exit 2) naming it" 'rc_eq 2 && has tests/external && lacks "ok:"'
check "M3: a token in the file behind the symlinked directory never reaches the output" 'rc_eq 2 && lacks_tok onboarding/ghost#leak && lacks "unknown scenario"'
base; m3_outside; src "$m3o/x.txt" onboarding/ghost#leak; ln -s "$m3o/x.txt" "$root/tests/b.txt"
ck
check "M3: a symlinked single file under tests is refused (exit 2) naming it" 'rc_eq 2 && has tests/b.txt && lacks_tok onboarding/ghost#leak'
base; ln -s a.txt "$root/tests/alias.txt"; ck
check "M3: a symlink to a file inside the checkout is refused too" 'rc_eq 2 && has tests/alias.txt'
base; m3_outside; mkdir -p "$root/tests/real"; src "$root/tests/real/b.txt" onboarding/ghost#fine; ln -s "$m3o" "$root/tests/real/ext"
run check --spec spec --sources 'tests/**/*.txt' --reports reports/j.xml --not-before "$nb"
check "M3: a nested symlinked directory below a real one is refused naming it" 'rc_eq 2 && has tests/real/ext'
base; mkdir -p "$root/tests/real"; src "$root/tests/real/b.txt" onboarding/trim#strips; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit
run check --spec spec --sources 'tests/**/*.txt' --reports reports/j.xml --not-before "$nb"
check "M3: a plain tests tree with a recursive glob still exits 0" 'rc_eq 0'
base; m3_outside; src "$m3o/x.txt" onboarding/ghost#leak; ln -s "$m3o" "$root/tests/external"
printf 'reports = ["reports/j.xml"]\nsources = ["tests/**/*.txt"]\n' > "$root/coverage.toml"
run check --config coverage.toml --spec spec --not-before "$nb"
check "M3: a symlinked directory reached by a config sources glob is refused too" 'rc_eq 2 && has tests/external && lacks_tok onboarding/ghost#leak'

# ---- fix pass 8 (P1): the config path is contained ----
# Contract: a relative --config (or one inside the working directory) passes the no-symlink rule before it is
# opened: a symlinked config file or a symlinked ancestor makes `clean` and `check` exit 2 naming it, without
# reading the target. The target's `reports` names a sibling file that must survive `clean`.
p_outside() { po="$work/outside-p-$n"; rm -rf "$po"; mkdir -p "$po"; }
p1_fixture() { # symlink openspec/coverage.toml to a target config naming reports/victim.xml
  clean_fixture; p_outside; valid_xml "$root/reports/victim.xml"
  printf 'reports = ["reports/victim.xml"]\nsources = ["tests/*.txt"]\n' > "$po/coverage.toml"
  ln -s "$po/coverage.toml" "$root/openspec/coverage.toml"
}
p1_fixture
run clean --config openspec/coverage.toml
check "P1: clean with a symlinked config file exits 2 naming it" 'rc_eq 2 && has openspec/coverage.toml'
check "P1: clean never read the symlinked config (its report survives)" '[ -e "$root/reports/victim.xml" ] && [ -e "$root/reports/a.xml" ]'
base; p_outside; printf 'reports = ["reports/j.xml"]\nsources = ["tests/*.txt"]\n' > "$po/coverage.toml"; ln -s "$po/coverage.toml" "$root/openspec/coverage.toml"
run check --config openspec/coverage.toml --spec spec --not-before "$nb"
check "P1: check with a symlinked config file exits 2 naming it" 'rc_eq 2 && has openspec/coverage.toml && lacks "ok:"'
clean_fixture; p_outside; valid_xml "$root/reports/victim.xml"; rm -rf "$root/openspec"
mkdir -p "$po/openspec"; printf 'reports = ["reports/victim.xml"]\n' > "$po/openspec/coverage.toml"; ln -s "$po/openspec" "$root/openspec"
run clean --config openspec/coverage.toml
check "P1: clean with a symlinked openspec ancestor exits 2 naming it" 'rc_eq 2 && has openspec && [ -e "$root/reports/victim.xml" ]'
base; p_outside; rm -rf "$root/openspec"; mkdir -p "$po/openspec"; printf 'reports = ["reports/j.xml"]\nsources = ["tests/*.txt"]\n' > "$po/openspec/coverage.toml"; ln -s "$po/openspec" "$root/openspec"
run check --config openspec/coverage.toml --spec spec --not-before "$nb"
check "P1: check with a symlinked openspec ancestor exits 2 naming it" 'rc_eq 2 && has openspec && lacks "ok:"'
base; mkdir -p "$root/cfg"; printf 'reports = ["reports/j.xml"]\nsources = ["tests/*.txt"]\n' > "$root/cfg/real.toml"; ln -s real.toml "$root/cfg/link.toml"
run check --config cfg/link.toml --spec spec --not-before "$nb"
check "P1: a config symlinked to a file inside the checkout is refused too" 'rc_eq 2 && has cfg/link.toml && lacks "ok:"'

# ---- fix pass 8 (P2): pending metadata is contained ----
# Contract: the pending lookup's tasks.md and sprint-contract.md pass the no-symlink rule before being read; a
# symlinked one makes `check` exit 1 naming it. It never authorizes the exemption and is never read.
notrim_fixture; p_outside; two_layer_tasks p2-src; cp "$root/p2-src/tasks.md" "$po/tasks.md"
mkdir -p "$root/openspec/changes/feat-x"; ln -s "$po/tasks.md" "$root/openspec/changes/feat-x/tasks.md"; pcfg 'feat-x = ["onboarding/trim"]'; ckc
check "P2: a symlinked tasks.md exits 1 naming it and authorizes nothing" 'rc_eq 1 && has feat-x/tasks.md && lacks "ok:" && lacks "(1 pending)"'
pend_fixture openspec/changes/feat-x; p_outside
printf '# Sprint contract\n\n## :backend\nEvaluated at: abc1234\n\n## :frontend\nEvaluated at: def5678\n' > "$po/sprint-contract.md"
ln -s "$po/sprint-contract.md" "$root/openspec/changes/feat-x/sprint-contract.md"; ckc
check "P2: a symlinked sprint-contract.md exits 1 naming it, refused rather than read" 'rc_eq 1 && has feat-x/sprint-contract.md && lacks "already evaluated" && lacks "ok:"'
pend_fixture openspec/changes/archive/feat-x; p_outside
printf '# Sprint contract\n\n## :backend\nEvaluated at: abc1234\n' > "$po/sprint-contract.md"
ln -s "$po/sprint-contract.md" "$root/openspec/changes/archive/feat-x/sprint-contract.md"; ckc
check "P2: a symlinked sprint-contract.md in an archived change is refused naming it" 'rc_eq 1 && has archive/feat-x/sprint-contract.md && lacks "ok:"'
pend_fixture openspec/changes/archive/feat-x; mv "$root/openspec/changes/archive/feat-x/tasks.md" "$root/openspec/changes/archive/feat-x/real-tasks.md"
ln -s real-tasks.md "$root/openspec/changes/archive/feat-x/tasks.md"; ckc
check "P2: a tasks.md symlinked to a file in the same change is refused too" 'rc_eq 1 && has archive/feat-x/tasks.md && lacks "ok:"'

# ---- fix pass 8 (P3): source expansion never traverses symlinks ----
# Contract: each pattern's literal prefix (up to the first component with a glob character) passes the
# no-symlink rule first; during expansion any symlink encountered (file or directory, any depth) is refused
# with exit 2 naming it, before any source file is read. Real files keep their glob semantics.
p3_base() { base; src "$root/tests/a.txt" "${base_tokens[@]}"; p_outside; src "$po/secret-leak.txt" onboarding/ghost#leak; }
p3_clean_output() { lacks_tok onboarding/ghost#leak && lacks secret-leak && lacks "unknown scenario" && lacks "ok:"; }
p3_base; ln -s "$po" "$root/tests/external"
run check --spec spec --sources 'tests/**/*.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a symlinked directory reached by ** is refused; the outside file is never named" 'rc_eq 2 && has tests/external && p3_clean_output'
p3_base; ln -s "$po" "$root/tests/external"
run check --spec spec --sources 'tests/*/*.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a symlinked directory reached by a single * component is refused; the outside file is never named" 'rc_eq 2 && has tests/external && p3_clean_output'
p3_base; ln -s "$po" "$root/linked"
run check --spec spec --sources 'linked/*.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a symlinked literal prefix (linked/*.txt) is refused naming it" 'rc_eq 2 && has linked && p3_clean_output'
p3_base; ln -s "$po" "$root/linked"
run check --spec spec --sources 'tests/*.txt' 'linked/*.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a symlinked literal prefix in a second pattern is refused though the first is fine" 'rc_eq 2 && has linked && p3_clean_output'
p3_base; mkdir -p "$root/tests/deep"; ln -s "$po" "$root/tests/deep/hop"
run check --spec spec --sources 'tests/deep/hop/*.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a symlinked directory in a deeper literal prefix is refused naming it" 'rc_eq 2 && has tests/deep/hop && p3_clean_output'
p3_base; ln -s "$po" "$root/linked"
run check --spec spec --sources 'linked/secret-leak.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a glob-free pattern through a symlinked directory is refused naming it" 'rc_eq 2 && has linked && p3_clean_output'
p3_base; ln -s "$po/secret-leak.txt" "$root/tests/leak.txt"
run check --spec spec --sources 'tests/leak.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a glob-free pattern naming a symlinked file is refused naming it" 'rc_eq 2 && has tests/leak.txt && p3_clean_output'
base; ln -s "$work/nowhere-$n" "$root/tests/dangling.txt"
ck
check "P3: a dangling symlink matched by a glob is refused naming it" 'rc_eq 2 && has tests/dangling.txt && lacks "ok:"'
p3_base; ln -s "$po" "$root/tests/external"
printf 'reports = ["reports/j.xml"]\nsources = ["tests/*/*.txt"]\n' > "$root/coverage.toml"
run check --config coverage.toml --spec spec --not-before "$nb"
check "P3: the same refusal applies to a config sources glob" 'rc_eq 2 && has tests/external && p3_clean_output'
p3_base; mkdir -p "$root/tests/one/two"; src "$root/tests/one/two/c.txt" onboarding/ghost#fine
ln -s "$po" "$root/tests/one/two/hop"
run check --spec spec --sources 'tests/**/*.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a symlink three levels down a real tree is refused naming it" 'rc_eq 2 && has tests/one/two/hop && p3_clean_output'
# glob semantics stay for real files
base; mkdir -p "$root/tests/one/two"; src "$root/tests/one/two/c.txt" onboarding/trim#strips; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit
run check --spec spec --sources 'tests/**/*.txt' --reports reports/j.xml --not-before "$nb"
check "P3: ** across nested real directories still works" 'rc_eq 0'
base; run check --spec spec --sources 'tests/a.tx?' --reports reports/j.xml --not-before "$nb"
check "P3: ? still matches a real file" 'rc_eq 0'
base; run check --spec spec --sources 'tests/[a].txt' --reports reports/j.xml --not-before "$nb"
check "P3: [..] still matches a real file" 'rc_eq 0'
base; run check --spec spec --sources 'tests/a.txt' --reports reports/j.xml --not-before "$nb"
check "P3: a pattern with no glob characters naming a real file still works" 'rc_eq 0'

# ---- fix pass 8 (P4): sources and reports do not overlap ----
# Contract: when an expanded source file is the same file as a declared report (resolved real paths, so a ./
# alias still matches), `check` exits 2 naming it: "source also listed as a report".
p4_fixture() { # the tokens live only in the report, which the sources glob also expands
  base; rm -f "$root/tests/a.txt"
  junit "$root/tests/results.xml" "${base_pass[@]}"
}
p4_fixture
run check --spec spec --sources 'tests/**/*' --reports tests/results.xml --not-before "$nb"
check "P4: a report that the sources glob also expands exits 2, not PASS" 'rc_eq 2 && has tests/results.xml && has "source also listed as a report" && lacks "ok:"'
p4_fixture
run check --spec spec --sources 'tests/*' --reports ./tests/results.xml --not-before "$nb"
check "P4: a ./ spelling of the report still matches the source" 'rc_eq 2 && has "source also listed as a report" && lacks "ok:"'
p4_fixture
run check --spec spec --sources './tests/*' --reports tests/results.xml --not-before "$nb"
check "P4: a ./ spelling of the source pattern still matches the report" 'rc_eq 2 && has "source also listed as a report" && lacks "ok:"'
p4_fixture
printf 'reports = ["tests/results.xml"]\nsources = ["tests/**/*"]\n' > "$root/coverage.toml"
run check --config coverage.toml --spec spec --not-before "$nb"
check "P4: the overlap is refused when both come from the config" 'rc_eq 2 && has tests/results.xml && has "source also listed as a report" && lacks "ok:"'
p4_fixture; junit "$root/reports/j.xml" "${base_pass[@]}"
run check --spec spec --sources 'tests/**/*' --reports reports/j.xml tests/results.xml --not-before "$nb"
check "P4: one overlapping report among several is enough to refuse" 'rc_eq 2 && has tests/results.xml && has "source also listed as a report"'

# ---- fix pass 9 (U1): check's --spec tree is contained like effective/merge inputs ----
# Contract: a relative or inside-the-working-directory --spec (absolute paths inside it included) with a symlinked
# component at or below the working directory, or a symlinked capability directory or spec.md in it, exits 2 naming
# it before any spec is read. A --spec outside the working directory keeps today's behaviour.
u1_spec() { # DIR : one-scenario spec at DIR/a/spec.md
  mkdir -p "$1/a"
  printf '# a Specification\n\n## Purpose\nSECRET-U1 purpose text.\n\n## Requirements\n\n### Requirement: Thing\nThe system SHALL do it.\n\n#### Scenario: [a/b] The thing\n- **WHEN** x\n- **THEN** y\n' > "$1/a/spec.md"
}
u1_fixture() { new_root; src "$root/tests/a.txt" 'a/b#k'; junit "$root/reports/j.xml" "a/b#k t|pass"; mkdir -p "$work/outside-u1-$n"; }
u1_refused() { # description, offender : exit 2, offender named, target content never shown, no pass line
  local desc="$1" off="$2" ok=1
  rc_eq 2 || ok=0; has "$off" || ok=0; lacks SECRET-U1 || ok=0; lacks "ok:" || ok=0
  if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "ok   $desc"; else fail=$((fail + 1)); echo "FAIL $desc (rc=$rc)"; fi
}
u1_fixture; u1_spec "$work/outside-u1-$n"; mkdir -p "$root/openspec/specs/a"; ln -s "$work/outside-u1-$n/a/spec.md" "$root/openspec/specs/a/spec.md"
run check --spec openspec/specs --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
u1_refused "U1: a --spec whose spec.md is a symlink to outside exits 2 naming it" "openspec/specs/a/spec.md"
u1_fixture; u1_spec "$work/outside-u1-$n"; ln -s "$work/outside-u1-$n/a" "$root/openspec/specs/a"
run check --spec openspec/specs --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
u1_refused "U1: a --spec whose capability directory is a symlink exits 2 naming it" "openspec/specs/a"
u1_fixture; u1_spec "$work/outside-u1-$n"; mkdir -p "$root/inside-u1/a"; ln -s "$work/outside-u1-$n/a/spec.md" "$root/inside-u1/a/spec.md"
run check --spec "$root/inside-u1" --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
u1_refused "U1: an absolute --spec inside the working directory with a symlinked spec.md exits 2 naming it" "inside-u1/a/spec.md"
u1_fixture; u1_spec "$work/scratch-u1-$n"
run check --spec "$work/scratch-u1-$n" --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "U1: a scratch --spec outside the working directory still works" 'rc_eq 0 && has "ok:"'

# ---- fix pass 9 (U2): clean refuses a report that is also an expanded source ----
# Contract: with a --config that has `sources`, clean expands them like check and, before deleting anything, refuses
# any report that is the same file as an expanded source: exit 2 "source also listed as a report", nothing deleted.
u2_fixture() { new_root; junit "$root/tests/fixture.xml" "x/y#z t|pass"; valid_xml "$root/reports/a.xml"; }
u2_fixture; printf 'sources = ["tests/*.xml"]\nreports = ["reports/a.xml", "tests/fixture.xml"]\n' > "$root/coverage.toml"
run clean --config coverage.toml
check "U2: a report that is also an expanded source exits 2 naming it" 'rc_eq 2 && has "source also listed as a report" && has tests/fixture.xml'
check "U2: the overlapping fixture and the other listed report both survive" '[ -e "$root/tests/fixture.xml" ] && [ -e "$root/reports/a.xml" ]'
u2_fixture; printf 'sources = ["tests/*.xml"]\nreports = ["./tests/fixture.xml"]\n' > "$root/coverage.toml"
run clean --config coverage.toml
check "U2: a ./ spelling of the overlapping report is refused too" 'rc_eq 2 && has "source also listed as a report" && [ -e "$root/tests/fixture.xml" ]'
u2_fixture; printf 'sources = ["tests/*.txt"]\nreports = ["reports/a.xml"]\n' > "$root/coverage.toml"
run clean --config coverage.toml
check "U2: a config without overlap still cleans" 'rc_eq 0 && [ ! -e "$root/reports/a.xml" ] && [ -e "$root/tests/fixture.xml" ]'

# ---- fix pass 9 (U3): a near-token (key ending in a hyphen) is malformed, not ignored ----
# Contract: a string that would be <cap>/<slug>#<key> except that its key ends in hyphens is reported as
# "malformed test token" naming it, exit 1, in sources and in report testcase names (whole-token boundaries as today).
base; src "$root/tests/a.txt" "${base_tokens[@]}" 'a/b#missing-'; ck
check "U3: a near-token in a source exits 1 naming it as a malformed test token" 'rc_eq 1 && has "malformed test token" && has "a/b#missing-"'
new_root; mkdir -p "$root/spec/a"
printf '# a Specification\n\n## Requirements\n\n### Requirement: Thing\nThe system SHALL do it.\n\n#### Scenario: [a/b] The thing\n- **WHEN** x\n- **THEN** y\n' > "$root/spec/a/spec.md"
src "$root/tests/a.txt" 'a/b#good' 'a/b#missing-'; junit "$root/reports/j.xml" "a/b#good t|pass"; ck
check "U3: source a/b#good plus a/b#missing- exits 1 naming the near-token" 'rc_eq 1 && has "malformed test token" && has "a/b#missing-"'
src "$root/tests/a.txt" 'a/b#good' 'a/b#multi--'; ck
check "U3: a key ending in several hyphens is a near-token too" 'rc_eq 1 && has "malformed test token" && has "a/b#multi--"'
src "$root/tests/a.txt" 'a/b#good'; junit "$root/reports/j.xml" "a/b#good t|pass" "a/b#bad- t|fail"; ck
check "U3: a near-token on a failing report testcase exits 1 naming it" 'rc_eq 1 && has "malformed test token" && has "a/b#bad-"'
src "$root/tests/a.txt" 'a/b#good'; junit "$root/reports/j.xml" "a/b#good t|pass" "a/b#kk-x t|fail"; ck
check "U3: a hyphen inside a key is still an ordinary unknown token, not malformed" 'rc_eq 1 && lacks "malformed test token"'

# ---- fix pass 10 (X1): an unreadable source directory fails closed ----
# Contract: if expanding `sources` cannot list a directory it would descend into, check and clean exit 2 naming
# that directory ("cannot scan source directory") before reading any source.
x1_fixture() {
  new_root; mkdir -p "$root/spec/a" "$root/tests/locked"
  printf '# a Specification\n\n## Requirements\n\n### Requirement: Thing\nThe system SHALL do it.\n\n#### Scenario: [a/b] The thing\n- **WHEN** x\n- **THEN** y\n' > "$root/spec/a/spec.md"
  src "$root/tests/a.txt" 'a/b#first'; src "$root/tests/locked/b.txt" 'a/b#second'
  junit "$root/reports/j.xml" "a/b#first t|pass"
}
if [ "$(id -u)" -eq 0 ]; then
  echo "note: running as root, permissions do not apply; skipping X1 cases"
else
  x1_fixture; chmod 000 "$root/tests/locked"
  run check --spec spec --sources 'tests/**/*.txt' --reports reports/j.xml --not-before "$nb"
  chmod 755 "$root/tests/locked"
  check "X1: check with an unreadable source directory exits 2 naming it" 'rc_eq 2 && has "cannot scan source directory" && has tests/locked'
  check "X1: the unreadable directory does not read as PASS" 'lacks "ok:"'
  x1_fixture; chmod 000 "$root/tests/locked"
  printf 'sources = ["tests/**/*.txt"]\nreports = ["reports/j.xml"]\n' > "$root/coverage.toml"
  run clean --config coverage.toml
  chmod 755 "$root/tests/locked"
  check "X1: clean with an unreadable source directory exits 2 naming it" 'rc_eq 2 && has "cannot scan source directory" && has tests/locked'
  check "X1: clean deletes nothing when a source directory is unreadable" '[ -e "$root/reports/j.xml" ]'
fi

# ---- fix pass 10 (X2): a Python without tomllib exits 2 with a message, not a traceback ----
x2_fixture() { base; }
x2_fixture
x2_out=$(cd "$root" && python3 -I -c '
import importlib.abc, runpy, sys
class Block(importlib.abc.MetaPathFinder):
    def find_spec(self, name, path=None, target=None):
        if name == "tomllib" or name.startswith("tomllib."):
            raise ModuleNotFoundError("No module named tomllib")
        return None
sys.meta_path.insert(0, Block())
sys.modules.pop("tomllib", None)
sys.argv = [sys.argv[1], "check", "--spec", "spec", "--sources", "tests/*.txt", "--reports", "reports/j.xml"]
runpy.run_path(sys.argv[0], run_name="__main__")
' "$script" 2>&1); x2_rc=$?
out="$x2_out"; rc=$x2_rc
check "X2: without tomllib the script exits 2" 'rc_eq 2'
check "X2: without tomllib it says python 3.11 or newer is required" 'has "python 3.11 or newer required"'
check "X2: without tomllib there is no traceback" 'lacks Traceback'

# ---- fix pass 11 (AA1): an emptied capability is deleted, not written requirement-less ----
# Contract: when a delta leaves a capability with no requirements, merge deletes its spec.md (and the
# directory if then empty) and prints "removed: <cap>"; effective --out omits it; other capabilities are untouched.
aa1_fixture() {
  living_fixture; mkdir -p "$root/living/billing"
  printf '# billing Specification\n\n## Requirements\n\n### Requirement: Invoice totals\nThe system SHALL total invoices.\n\n#### Scenario: [billing/sum] Sum of lines\n- **WHEN** an invoice has lines\n- **THEN** the total is their sum\n' > "$root/living/billing/spec.md"
  delta <<'EOF'
## REMOVED Requirements

### Requirement: Name validation
**Reason**: x.
**Migration**: none.

### Requirement: Name trimming
**Reason**: x.
**Migration**: none.

### Requirement: Legacy banner
**Reason**: x.
**Migration**: none.
EOF
}
aa1_fixture; bill=$(sha256sum "$root/living/billing/spec.md")
run merge --living living --change change
check "AA1: merge removing a capability's last requirement exits 0" 'rc_eq 0'
check "AA1: merge deletes the emptied capability's spec.md and its empty directory" '[ ! -e "$root/living/onboarding/spec.md" ] && [ ! -e "$root/living/onboarding" ]'
check "AA1: merge prints removed: onboarding" 'has "removed: onboarding"'
check "AA1: merge leaves another capability untouched" '[ "$(sha256sum "$root/living/billing/spec.md")" = "$bill" ]'
src "$root/tests/a.txt" billing/sum#adds; junit "$root/reports/j.xml" "billing/sum#adds a|pass"
run check --spec living --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "AA1: check on the merged living tree with tokens only for the remaining capability exits 0" 'rc_eq 0 && lacks "unknown scenario"'
aa1_fixture
run effective --living living --change change --out eff-aa1
check "AA1: effective --out omits the emptied capability" 'rc_eq 0 && [ ! -e "$root/eff-aa1/onboarding/spec.md" ] && [ -f "$root/eff-aa1/billing/spec.md" ]'
src "$root/tests/a.txt" billing/sum#adds; junit "$root/reports/j.xml" "billing/sum#adds a|pass"
run check --spec eff-aa1 --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "AA1: check on the effective tree with tokens only for the remaining capability exits 0" 'rc_eq 0'
aa1_fixture; run effective --living living --change change
check "AA1: effective stdout does not print the emptied capability's heading" 'rc_eq 0 && lacks "onboarding Specification"'
# control: removing only some requirements keeps the capability
aa1_fixture
delta <<'EOF'
## REMOVED Requirements

### Requirement: Legacy banner
**Reason**: x.
**Migration**: none.
EOF
run merge --living living --change change
check "AA1: removing only some requirements keeps the capability's spec.md" 'rc_eq 0 && [ -f "$root/living/onboarding/spec.md" ] && lacks "removed: onboarding"'

# ---- fix pass 11 (AA2): writes never truncate in place ----
# Contract: each spec.md is written by creating a new file in the same directory and renaming it over the
# destination; a destination with a link count above 1 is refused (exit 1, nothing written, named).
aa2_fixture() {
  living_fixture; mkdir -p "$root/change/specs/billing"
  delta <<'EOF'
## ADDED Requirements

### Requirement: Name length
The system SHALL cap names at 80 characters.

#### Scenario: [onboarding/too-long] Name too long
- **WHEN** the name exceeds 80 characters
- **THEN** the form is rejected
EOF
  printf '## ADDED Requirements\n\n### Requirement: Invoice totals\nThe system SHALL total invoices.\n\n#### Scenario: [billing/sum] Sum of lines\n- **WHEN** x\n- **THEN** y\n' > "$root/change/specs/billing/spec.md"
  victim="$work/victim-$n.md"; rm -f "$victim"
}
aa2_fixture; ln "$root/living/onboarding/spec.md" "$victim"; vh=$(sha256sum "$victim"); lh=$(sha256sum "$root/living/onboarding/spec.md")
run merge --living living --change change
check "AA2: merge into a hard-linked spec.md exits 1 naming it" 'rc_eq 1 && has onboarding/spec.md'
check "AA2: the file hard-linked to the destination is unchanged" '[ "$(sha256sum "$victim")" = "$vh" ]'
check "AA2: the refused destination is unchanged and nothing else is written" '[ "$(sha256sum "$root/living/onboarding/spec.md")" = "$lh" ] && [ ! -e "$root/living/billing" ]'
aa2_fixture; mkdir -p "$root/eff-aa2/onboarding"; printf 'victim body\n' > "$victim"; ln "$victim" "$root/eff-aa2/onboarding/spec.md"; vh=$(sha256sum "$victim")
run effective --living living --change change --out eff-aa2
check "AA2: effective --out onto a hard-linked spec.md exits 1 naming it" 'rc_eq 1 && has onboarding/spec.md'
check "AA2: effective --out leaves the hard-linked file unchanged and writes nothing else" '[ "$(sha256sum "$victim")" = "$vh" ] && [ ! -e "$root/eff-aa2/billing" ]'
aa2_fixture; : > "$work/aa2-tmp-$n"
run merge --living living --change change
check "AA2: a normal merge (link count 1) still works" 'rc_eq 0 && grep -q onboarding/too-long "$root/living/onboarding/spec.md" && [ -f "$root/living/billing/spec.md" ]'
check "AA2: a normal merge leaves no temporary file behind" '[ "$(find "$root/living" -type f | wc -l)" -eq 2 ]'
aa2_fixture; before=$(tree_hash "$root/living"); run merge --living living --change change; run merge --living living --change change
check "AA2: merging the same delta twice never leaves the destination linked or half-written" '[ -f "$root/living/onboarding/spec.md" ] && [ "$(stat -c %h "$root/living/onboarding/spec.md")" -eq 1 ]'

# ---- fix pass 11 (AA3): a report entry may be a glob ----
# Contract: expanded with the same contained walker as sources. check: each pattern must match at least one
# fresh report (else it is a missing report, named); every matched file is read and checked for freshness.
# clean: every current match is validated and deleted, all-or-nothing; a pattern matching nothing is fine.
aa3_dir=build/test-results/test
aa3_fixture() { # tokens split across two matches of a glob; j.xml removed
  base; rm -f "$root/reports/j.xml"; mkdir -p "$root/$aa3_dir"
  junit "$root/$aa3_dir/a.xml" "${base_pass[0]}" "${base_pass[1]}"; junit "$root/$aa3_dir/b.xml" "${base_pass[2]}"
}
gck() { run check --spec spec --sources 'tests/*.txt' --not-before "$nb" --reports "$@"; }
aa3_fixture; gck "$aa3_dir/*.xml"
check "AA3: a glob matching two fresh reports with tokens split across them exits 0" 'rc_eq 0'
aa3_fixture; printf 'reports = ["%s/*.xml"]\nsources = ["tests/*.txt"]\n' "$aa3_dir" > "$root/coverage.toml"
run check --config coverage.toml --spec spec --not-before "$nb"
check "AA3: a glob in the config's reports works the same" 'rc_eq 0'
aa3_fixture; gck "$aa3_dir/?.xml"
check "AA3: ? matches reports" 'rc_eq 0'
aa3_fixture; gck "$aa3_dir/[ab].xml"
check "AA3: [..] matches reports" 'rc_eq 0'
aa3_fixture; mkdir -p "$root/build/test-results/test/sub"; mv "$root/$aa3_dir/b.xml" "$root/$aa3_dir/sub/b.xml"; gck 'build/**/*.xml'
check "AA3: ** reaches reports in nested directories" 'rc_eq 0'
aa3_fixture; touch -d "@$((now - 7200))" "$root/$aa3_dir/b.xml"; gck "$aa3_dir/*.xml"
check "AA3: one stale file matched by the glob exits 1 naming it" 'rc_eq 1 && has "$aa3_dir/b.xml" && has stale'
aa3_fixture; junit "$root/$aa3_dir/b.xml" "onboarding/trim#strips trims|fail"; gck "$aa3_dir/*.xml"
check "AA3: a failing testcase in a matched file exits 1 naming its token" 'rc_eq 1 && has_tok onboarding/trim#strips'
aa3_fixture; gck "nothing/*.xml"
check "AA3: a glob matching nothing as the only entry exits 2 naming the pattern" 'rc_eq 2 && has "nothing/*.xml" && lacks "ok:"'
aa3_fixture; junit "$root/reports/j.xml" "${base_pass[@]}"; gck reports/j.xml "nothing/*.xml"
check "AA3: a glob matching nothing beside a fresh report exits 1 naming the pattern" 'rc_eq 1 && has "nothing/*.xml"'
aa3_fixture; gck "$aa3_dir/*.xml" "other/*.xml"
check "AA3: a matching glob beside a pattern that matches nothing is a partial set (exit 1)" 'rc_eq 1 && has "other/*.xml"'
aa3_fixture; junit "$root/reports/j.xml" "${base_pass[@]}"; gck reports/j.xml
check "AA3: a plain report path behaves as before" 'rc_eq 0'
# refusals on glob patterns (J1 rules and containment)
for bad in 'build/*.json' '.hidden/*.xml' 'openspec/*.xml' '../*.xml' '/tmp/*.xml'; do
  aa3_fixture; gck "$bad"
  check "AA3: the glob $bad is refused (exit 2) naming it" 'rc_eq 2 && has "$bad" && lacks "ok:"'
done
aa3_fixture; m3_outside; junit "$m3o/x.xml" "onboarding/ghost#leak g|pass"; ln -s "$m3o" "$root/build/test-results/ext"
gck 'build/test-results/*/*.xml'
check "AA3: a glob reaching a symlinked directory is refused (exit 2) naming the link" 'rc_eq 2 && has build/test-results/ext && lacks "ok:" && lacks_tok onboarding/ghost#leak'
# clean
aa3_clean_fixture() { aa3_fixture; valid_xml "$root/$aa3_dir/a.xml"; valid_xml "$root/$aa3_dir/b.xml"; mkdir -p "$root/build/test-results/other"; valid_xml "$root/build/test-results/other/keep.xml"; }
aa3_clean_fixture; run clean --reports "$aa3_dir/*.xml"
check "AA3: clean deletes every file the glob matches" 'rc_eq 0 && [ ! -e "$root/$aa3_dir/a.xml" ] && [ ! -e "$root/$aa3_dir/b.xml" ]'
check "AA3: clean keeps an unmatched sibling and names the removed files" '[ -e "$root/build/test-results/other/keep.xml" ] && has "$aa3_dir/a.xml" && has "$aa3_dir/b.xml" && lacks keep.xml'
aa3_clean_fixture; printf 'reports = ["%s/*.xml"]\n' "$aa3_dir" > "$root/coverage.toml"; run clean --config coverage.toml
check "AA3: clean with a glob from the config deletes the matches" 'rc_eq 0 && [ ! -e "$root/$aa3_dir/a.xml" ] && [ -e "$root/build/test-results/other/keep.xml" ]'
aa3_clean_fixture; run clean --reports "nothing/*.xml"
check "AA3: clean with a glob matching nothing exits 0 and deletes nothing" 'rc_eq 0 && [ -e "$root/$aa3_dir/a.xml" ]'
aa3_clean_fixture; printf 'not xml at all\n' > "$root/$aa3_dir/b.xml"; run clean --reports "$aa3_dir/*.xml"
check "AA3: clean with one non-JUnit match is all-or-nothing (exit 2, names it, deletes nothing)" 'rc_eq 2 && has "$aa3_dir/b.xml" && [ -e "$root/$aa3_dir/a.xml" ] && [ -e "$root/$aa3_dir/b.xml" ]'
aa3_clean_fixture; m3_outside; valid_xml "$m3o/x.xml"; ln -s "$m3o" "$root/build/test-results/ext"; run clean --reports 'build/test-results/*/*.xml'
check "AA3: clean with a glob reaching a symlinked directory is refused (exit 2) and deletes nothing" 'rc_eq 2 && has build/test-results/ext && [ -e "$m3o/x.xml" ] && [ -e "$root/$aa3_dir/a.xml" ]'
aa3_clean_fixture; run clean --reports "$aa3_dir/*.xml" "../*.xml"
check "AA3: clean with a .. glob is refused (exit 2) and deletes nothing" 'rc_eq 2 && [ -e "$root/$aa3_dir/a.xml" ]'

# ---- fix pass 12 (EE1): testcases are read only along the suite hierarchy ----
# Contract: testcases count only as direct children of a testsuite that is the root or a direct child of a
# testsuites/testsuite. Anything inside system-out, properties or a testcase's children is ignored.
ee1_run() { # xml body for the single report; source holds one token
  base; src "$root/tests/a.txt" onboarding/empty-name#rejects-blank onboarding/long-name#limit onboarding/trim#strips
  printf '<?xml version="1.0"?>\n%s\n' "$1" > "$root/reports/j.xml"; ck
}
ee1_two='<testcase name="onboarding/long-name#limit x"/><testcase name="onboarding/trim#strips x"/>'
ee1_run "<testsuite tests=\"0\"><system-out><testsuite><testcase name=\"onboarding/empty-name#rejects-blank x\"/></testsuite></system-out>$ee1_two</testsuite>"
check "EE1: a testcase inside system-out is not credited (exit 1, no matching testcase)" 'rc_eq 1 && has "no matching testcase" && has_tok onboarding/empty-name#rejects-blank'
ee1_run "<testsuite><properties><testcase name=\"onboarding/empty-name#rejects-blank x\"/></properties>$ee1_two</testsuite>"
check "EE1: a testcase inside properties is not credited (exit 1)" 'rc_eq 1 && has "no matching testcase" && has_tok onboarding/empty-name#rejects-blank'
ee1_run "<testsuite><system-err><testsuites><testsuite><testcase name=\"onboarding/empty-name#rejects-blank x\"/></testsuite></testsuites></system-err>$ee1_two</testsuite>"
check "EE1: a testsuites tree inside system-err is not credited (exit 1)" 'rc_eq 1 && has "no matching testcase"'
ee1_run "<testsuite><testcase name=\"onboarding/empty-name#rejects-blank x\"><system-out><testcase name=\"onboarding/long-name#limit x\"/></system-out></testcase><testcase name=\"onboarding/trim#strips x\"/></testsuite>"
check "EE1: a testcase nested inside a testcase is not credited (exit 1)" 'rc_eq 1 && has "no matching testcase" && has_tok onboarding/long-name#limit'
ee1_run "<testsuites><testsuite><testsuite><testcase name=\"onboarding/empty-name#rejects-blank x\"/></testsuite>$ee1_two</testsuite></testsuites>"
check "EE1: testsuites > testsuite > testsuite > testcase is still credited (exit 0)" 'rc_eq 0'
ee1_run "<testsuite><testsuite><testcase name=\"onboarding/empty-name#rejects-blank x\"/></testsuite>$ee1_two</testsuite>"
check "EE1: a bare testsuite root with a nested testsuite is still credited (exit 0)" 'rc_eq 0'

# ---- fix pass 12 (EE2): a capability delta has a strict structure ----
# Contract: a level-two heading other than ## ADDED|MODIFIED|REMOVED|RENAMED Requirements (or ## Purpose) is
# refused naming it; so is a ### Requirement: outside a recognised section and a #### Scenario: before any
# requirement in its section. Exit 1, nothing written, merge and effective alike.
living_fixture
delta <<'EOF'
## MODIFED Requirements

### Requirement: Name trimming
The system SHALL trim everything.

#### Scenario: [onboarding/trim] Whitespace trimmed
- **WHEN** the name has outer spaces
- **THEN** they are removed
EOF
refused "EE2: a mistyped section heading (## MODIFED Requirements) is refused naming it" "MODIFED"
living_fixture
delta <<'EOF'
### Requirement: Orphan
The system SHALL be orphaned.

#### Scenario: [onboarding/orphan] Orphan
- **WHEN** x
- **THEN** y

## ADDED Requirements

### Requirement: Name length
The system SHALL cap names at 80 characters.

#### Scenario: [onboarding/too-long] Name too long
- **WHEN** the name exceeds 80 characters
- **THEN** the form is rejected
EOF
refused "EE2: a requirement before any section is refused naming it" "Orphan"
living_fixture
delta <<'EOF'
## ADDED Requirements

#### Scenario: [onboarding/loose] Loose scenario
- **WHEN** x
- **THEN** y
EOF
refused "EE2: a scenario directly under a section with no requirement is refused naming it" "onboarding/loose"
living_fixture
delta <<'EOF'
## Notes

Some prose.

## ADDED Requirements

### Requirement: Name length
The system SHALL cap names at 80 characters.

#### Scenario: [onboarding/too-long] Name too long
- **WHEN** the name exceeds 80 characters
- **THEN** the form is rejected
EOF
refused "EE2: an unknown level-two heading (## Notes) is refused naming it" "Notes"
living_fixture
delta <<'EOF'
## Purpose
Onboarding, revised.

## ADDED Requirements

### Requirement: Name length
The system SHALL cap names at 80 characters.

#### Scenario: [onboarding/too-long] Name too long
- **WHEN** the name exceeds 80 characters
- **THEN** the form is rejected
EOF
mg
check "EE2: a normal delta with ## Purpose still merges (exit 0)" 'rc_eq 0 && grep -q onboarding/too-long "$root/living/onboarding/spec.md"'

# ---- fix pass 13 (GG1): status and result attributes are matched by local name ----
# Contract: every attribute of a testcase whose local name is `status` or `result`, namespaced or not
# (several may coexist), is checked independently by the D1/E1 rules.
attrcase 'xmlns:j="urn:junit" j:status="notrun"'
check "GG1: a namespaced status=notrun exits 1 as skipped" 'rc_eq 1 && has_tok onboarding/trim#strips && has "matching testcase skipped"'
attrcase 'xmlns:j="urn:junit" j:result="failed"'
check "GG1: a namespaced result=failed exits 1 as failed" 'rc_eq 1 && has_tok onboarding/trim#strips && has "matching testcase failed"'
attrcase 'xmlns:j="urn:junit" status="run" j:result="failed"'
check "GG1: a plain status=run beside a namespaced result=failed exits 1 as failed" 'rc_eq 1 && has "matching testcase failed"'
attrcase 'xmlns:a="urn:a" xmlns:b="urn:b" a:status="run" b:status="skipped"'
check "GG1: two namespaced status attributes are each checked (one skipped exits 1)" 'rc_eq 1 && has "matching testcase skipped"'
attrcase 'xmlns:j="urn:junit" j:status="weird"'
check "GG1: an unknown namespaced status value exits 1 as not passing" 'rc_eq 1 && has "matching testcase not passing (status=weird)"'
# Regression guard: passes today and must keep passing.
attrcase 'xmlns:j="urn:junit" j:status="passed"'
check "GG1: a namespaced status=passed passes" 'rc_eq 0'

# ---- fix pass 13 (GG2): effective --out must be fresh ----
# Contract: `effective --out D` refuses (exit 1, names D, writes nothing) when D exists and is not an empty
# directory. A missing D or an existing empty directory works.
living_fixture; mkdir -p "$root/eff-g2"; echo stale > "$root/eff-g2/old.txt"; before=$(tree_hash "$root")
run effective --living living --change change --out eff-g2
check "GG2: --out into a non-empty directory exits 1 naming it" 'rc_eq 1 && has eff-g2'
check "GG2: a refused non-empty --out writes nothing" '[ "$before" = "$(tree_hash "$root")" ]'
living_fixture; mkdir -p "$root/eff-g2/onboarding"; echo stale > "$root/eff-g2/onboarding/spec.md"; before=$(tree_hash "$root")
run effective --living living --change change --out eff-g2
check "GG2: --out holding a stale capability tree is refused and left untouched" 'rc_eq 1 && has eff-g2 && [ "$before" = "$(tree_hash "$root")" ]'
living_fixture; : > "$root/eff-g2-file"
run effective --living living --change change --out eff-g2-file
check "GG2: --out that is an existing regular file exits 1 naming it" 'rc_eq 1 && has eff-g2-file && [ ! -s "$root/eff-g2-file" ]'
# Regression guards: pass today and must keep passing.
living_fixture; mkdir -p "$root/eff-g2"
run effective --living living --change change --out eff-g2
check "GG2: --out into an existing empty directory works" 'rc_eq 0 && [ -f "$root/eff-g2/onboarding/spec.md" ]'
living_fixture
run effective --living living --change change --out eff-g2
check "GG2: --out to a missing directory works" 'rc_eq 0 && [ -f "$root/eff-g2/onboarding/spec.md" ]'
# A delta that removes a capability's last requirement must not leave the capability behind in a reused --out.
living_fixture
mkdir -p "$root/living/legacy" "$root/change/specs/legacy"
cat > "$root/living/legacy/spec.md" <<'EOF'
# legacy Specification

## Purpose
Legacy behaviour that is being retired from the product entirely.

## Requirements

### Requirement: Old thing
The system SHALL do the old thing.

#### Scenario: [legacy/old] Old thing
- **WHEN** x
- **THEN** y
EOF
run effective --living living --change change --out eff-g2a
check "GG2: the first effective run keeps the legacy capability" 'rc_eq 0 && [ -f "$root/eff-g2a/legacy/spec.md" ]'
cat > "$root/change/specs/legacy/spec.md" <<'EOF'
## REMOVED Requirements

### Requirement: Old thing
**Reason**: retired.
**Migration**: none.
EOF
run effective --living living --change change --out eff-g2a
check "GG2: a second run into the same --out after the last requirement is removed is refused naming it" 'rc_eq 1 && has eff-g2a && [ -f "$root/eff-g2a/legacy/spec.md" ]'
run effective --living living --change change --out eff-g2b
check "GG2: a fresh --out after the removal has no trace of the removed capability" 'rc_eq 0 && [ -f "$root/eff-g2b/onboarding/spec.md" ] && [ ! -e "$root/eff-g2b/legacy" ]'

# ---- fix pass 14 (II1): testcase names are read by local name ----
# Contract: every attribute of a testcase whose local name is `name`, namespaced or not (several may
# coexist), is scanned for tokens and near-tokens exactly as the plain `name` is.
ii1_fixture() { # raw testcase XML: one scenario a/b with token a/b#k in the source
  new_root; mkdir -p "$root/spec/a"
  printf '# a Specification\n\n## Requirements\n\n### Requirement: Thing\nThe system SHALL do it.\n\n#### Scenario: [a/b] The thing\n- **WHEN** x\n- **THEN** y\n' > "$root/spec/a/spec.md"
  src "$root/tests/a.txt" 'a/b#k'
  printf '<?xml version="1.0"?>\n<testsuites><testsuite name="s">\n%s\n</testsuite></testsuites>\n' "$1" > "$root/reports/j.xml"
  ck
}
ii1_fixture '<testcase classname="c" name="a/b#k ok" time="0.1"/><testcase classname="c" xmlns:j="urn:junit" j:name="a/b#k" time="0.1"><failure message="boom">t</failure></testcase>'
check "II1: a passing name beside a failing namespaced j:name for the same token exits 1" 'rc_eq 1 && has_tok a/b#k'
ii1_fixture '<testcase classname="c" xmlns:j="urn:junit" j:name="a/b#k" time="0.1"/>'
check "II1: a lone passing testcase named only by j:name credits the scenario" 'rc_eq 0'
ii1_fixture '<testcase classname="c" name="a/b#k ok" xmlns:j="urn:junit" j:name="a/b#k-" time="0.1"/>'
check "II1: a near-token in j:name exits 1 as a malformed test token" 'rc_eq 1 && has "malformed test token" && has "a/b#k-"'
ii1_fixture '<testcase classname="c" name="a/b#k ok" time="0.1"/><testcase classname="c" xmlns:j="urn:junit" j:name="a/b#k-" time="0.1"><failure message="boom">t</failure></testcase>'
check "II1: a near-token in j:name on a failing testcase exits 1 as malformed" 'rc_eq 1 && has "malformed test token" && has "a/b#k-"'

# ---- fix pass 16 (KK1): requirement bodies after an intervening section ----
# Contract: a `### Requirement:` heading after a non-requirement `## ` section starts a new requirement
# block whose body (scenarios included) belongs to it, in a living spec and in a delta.
kk1_fixture() {
  new_root; mkdir -p "$root/living/onboarding" "$root/change/specs/onboarding"
  cat > "$root/living/onboarding/spec.md" <<'EOF'
# onboarding Specification

## Purpose
Onboarding of new people into the product.

## Requirements

### Requirement: Req A
The system SHALL do A.

#### Scenario: [onboarding/x] Scenario x
- **WHEN** a
- **THEN** b

## Other requirements

### Requirement: Req B
The system SHALL do B.

#### Scenario: [onboarding/y] Scenario y
- **WHEN** c
- **THEN** d
EOF
}
kk1_fixture
delta <<'EOF'
## REMOVED Requirements

### Requirement: Req B
**Reason**: retired.
**Migration**: none.
EOF
run effective --living living --change change
check "KK1: REMOVED of a requirement after an intervening section drops it and its scenario" 'rc_eq 0 && lacks "Req B" && lacks onboarding/y && has "Req A" && has onboarding/x && has "## Other requirements"'
kk1_fixture
delta <<'EOF'
## MODIFIED Requirements

### Requirement: Req B
The system SHALL do B differently (NEW-B).

#### Scenario: [onboarding/z] Scenario z
- **WHEN** e
- **THEN** f
EOF
run effective --living living --change change
check "KK1: MODIFIED of a requirement after an intervening section replaces its whole body" 'rc_eq 0 && has NEW-B && has onboarding/z && lacks onboarding/y && lacks "SHALL do B." && has onboarding/x'
kk1_fixture
src "$root/tests/a.txt" onboarding/x#ok; junit "$root/reports/j.xml" "onboarding/x#ok t|pass"
run check --spec living --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "KK1: check demands a token for a scenario after an intervening section" 'rc_eq 1 && has onboarding/y && has "no test token"'
kk1_fixture
mkdir -p "$root/change/specs/billing"
cat > "$root/change/specs/billing/spec.md" <<'EOF'
## ADDED Requirements

### Requirement: Invoice totals
The system SHALL total invoices.

#### Scenario: [billing/sum] Sum of lines
- **WHEN** a
- **THEN** b
EOF
run effective --living living --change change --out eff-kk1
check "KK1: a round trip with no delta for the capability keeps every line in order" 'rc_eq 0 && diff "$root/living/onboarding/spec.md" "$root/eff-kk1/onboarding/spec.md" >/dev/null'

# ---- fix pass 16 (KK2): config value types ----
# Contract: test_command not a string, reports/sources not an array of strings, or pending not a table of
# arrays of strings is a config problem: check and clean exit 2 naming the key, no traceback, nothing deleted.
kk2_case() { # description, key, toml line(s)
  local desc="$1" key="$2" cmd ok
  for cmd in check clean; do
    base; valid_xml "$root/reports/keep.xml"; printf '%s\n' "$3" > "$root/coverage.toml"
    if [ "$cmd" = check ]; then run check --config coverage.toml --spec spec --not-before "$nb"
    else run clean --config coverage.toml; fi
    ok=1
    rc_eq 2 || ok=0; has "$key" || ok=0; lacks Traceback || ok=0
    [ -e "$root/reports/j.xml" ] && [ -e "$root/reports/keep.xml" ] && [ -e "$root/tests/a.txt" ] || ok=0
    if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "ok   $desc ($cmd)"; else fail=$((fail + 1)); echo "FAIL $desc ($cmd) (rc=$rc)"; fi
  done
}
kk2_case "KK2: sources = 5 is a config problem" sources $'reports = ["reports/keep.xml"]\nsources = 5'
kk2_case "KK2: reports = 7 is a config problem" reports $'reports = 7\nsources = ["tests/*.txt"]'
kk2_case "KK2: sources = [1] is a config problem" sources $'reports = ["reports/keep.xml"]\nsources = [1]'
kk2_case "KK2: reports = [1] is a config problem" reports $'reports = [1]\nsources = ["tests/*.txt"]'
kk2_case "KK2: a non-string test_command is a config problem" test_command $'test_command = 5\nreports = ["reports/keep.xml"]\nsources = ["tests/*.txt"]'
kk2_case "KK2: a pending table holding a non-array is a config problem" feat-x $'reports = ["reports/keep.xml"]\nsources = ["tests/*.txt"]\n[pending]\nfeat-x = 5'
kk2_case "KK2: a pending array holding a non-string is a config problem" feat-x $'reports = ["reports/keep.xml"]\nsources = ["tests/*.txt"]\n[pending]\nfeat-x = [1]'

# ---- fix pass 17 (MM1): a symlinked report is refused before it is read ----
# Contract: a declared report path (or a glob match) that is a symlink, or has a symlinked component at or
# below the working directory, makes check and clean exit 2 naming the path; nothing is read or deleted.
mm1_fixture() { # a stale-looking fixture holds passing testcases; the real report is absent
  base; rm -f "$root/reports/j.xml"; mkdir -p "$root/openspec/fixtures"
  junit "$root/openspec/fixtures/passing.xml" "${base_pass[@]}"
}
mm1_fixture; ln -s ../openspec/fixtures/passing.xml "$root/reports/results.xml"
run check --spec spec --sources 'tests/*.txt' --reports reports/results.xml --not-before "$nb"
check "MM1: check refuses a report symlinked to a passing fixture (exit 2, naming it)" 'rc_eq 2 && has reports/results.xml && lacks "ok:"'
run clean --reports reports/results.xml
check "MM1: clean refuses a symlinked report (exit 2, naming it)" 'rc_eq 2 && has reports/results.xml'
check "MM1: clean leaves the link and its target in place" '[ -L "$root/reports/results.xml" ] && [ -e "$root/openspec/fixtures/passing.xml" ]'
mm1_fixture; ln -s ../openspec/fixtures/passing.xml "$root/reports/results.xml"
run check --spec spec --sources 'tests/*.txt' --reports 'reports/*.xml' --not-before "$nb"
check "MM1: check refuses a symlink matched by a report glob (exit 2, naming it)" 'rc_eq 2 && has reports/results.xml && lacks "ok:"'
run clean --reports 'reports/*.xml'
check "MM1: clean refuses a symlink matched by a report glob (exit 2, naming it)" 'rc_eq 2 && has reports/results.xml'
check "MM1: clean through a glob leaves the link and its target in place" '[ -L "$root/reports/results.xml" ] && [ -e "$root/openspec/fixtures/passing.xml" ]'
mm1_fixture; rm -rf "$root/reports"; mkdir -p "$root/real-reports"; junit "$root/real-reports/j.xml" "${base_pass[@]}"; ln -s real-reports "$root/reports"
run check --spec spec --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "MM1: check refuses a report under a symlinked reports directory (exit 2, naming it)" 'rc_eq 2 && has reports && lacks "ok:"'
run clean --reports reports/j.xml
check "MM1: clean refuses a report under a symlinked reports directory and deletes nothing" 'rc_eq 2 && has reports && [ -e "$root/real-reports/j.xml" ]'

# ---- fix pass 17 (MM2): merge and effective --out preflight every destination ----
# Contract: for every capability it will touch, the capability path, if it exists, must be a real directory
# and its spec.md, if it exists, a regular file; otherwise exit 1 naming the path and nothing is written.
mm2_fixture() {
  new_root; mkdir -p "$root/openspec/specs" "$root/change/specs/a" "$root/change/specs/b"
  local c
  for c in a b; do
    cat > "$root/change/specs/$c/spec.md" <<EOF
## ADDED Requirements

### Requirement: Thing $c
The system SHALL do $c.

#### Scenario: [$c/one] One
- **WHEN** x
- **THEN** y
EOF
  done
}
mm2_fixture; mkdir -p "$root/openspec/specs/b/spec.md"; before=$(tree_hash "$root")
run merge --living openspec/specs --change change
check "MM2: merge with a directory at a capability's spec.md exits 1 naming it" 'rc_eq 1 && has openspec/specs/b/spec.md'
check "MM2: that refused merge creates no other capability" '[ ! -e "$root/openspec/specs/a" ] && [ "$before" = "$(tree_hash "$root")" ]'
mm2_fixture; mkdir -p "$root/openspec/specs/b/spec.md"; before=$(tree_hash "$root")
run effective --living openspec/specs --change change --out out-mm2
check "MM2: effective --out with a directory at a living capability's spec.md exits 1 naming it" 'rc_eq 1 && has openspec/specs/b/spec.md'
check "MM2: that refused effective --out writes nothing" '[ ! -e "$root/out-mm2" ] && [ "$before" = "$(tree_hash "$root")" ]'
mm2_fixture; printf 'x\n' > "$root/openspec/specs/b"; before=$(tree_hash "$root")
run merge --living openspec/specs --change change
check "MM2: merge with a regular file at a capability path exits 1 naming it" 'rc_eq 1 && has openspec/specs/b'
check "MM2: that refused merge writes nothing" '[ ! -e "$root/openspec/specs/a" ] && [ "$before" = "$(tree_hash "$root")" ]'
mm2_fixture; printf 'x\n' > "$root/openspec/specs/b"; before=$(tree_hash "$root")
run effective --living openspec/specs --change change --out out-mm2
check "MM2: effective --out with a regular file at a living capability path exits 1 naming it" 'rc_eq 1 && has openspec/specs/b'
check "MM2: that refused effective --out writes nothing" '[ ! -e "$root/out-mm2" ] && [ "$before" = "$(tree_hash "$root")" ]'

# ---- hard-linked reports (change fix-spec-coverage-containment) ----
# Contract: check refuses a report file with more than one hard link before parsing it, exit 2 naming it.
hard_report() { base; mkdir -p "$root/openspec/fixtures"; mv "$root/reports/j.xml" "$root/openspec/fixtures/pass.xml"; ln "$root/openspec/fixtures/pass.xml" "$root/reports/j.xml"; }
hard_refused() { rc_eq 2 && has reports/j.xml && printf '%s\n' "$out" | grep -qiF 'more than one hard link' && lacks "ok:"; }
hard_report; ck
check "spec-coverage/hardlinked-report-refused#fixture-link-count-2 exits 2 naming the report, crediting nothing" '[ "$(stat -c %h "$root/reports/j.xml")" = 2 ] && hard_refused'
hard_report; run check --spec spec --sources 'tests/*.txt' --reports 'reports/*.xml' --not-before "$nb"
check "spec-coverage/hardlinked-report-refused#glob-matched a glob-matched hard-linked report is refused too" 'hard_refused'
base; printf 'not xml\n' > "$root/openspec/other"; rm "$root/reports/j.xml"; ln "$root/openspec/other" "$root/reports/j.xml"; ck
check "spec-coverage/hardlinked-report-refused#before-parsing the refusal comes before the file is parsed" 'hard_refused && lacks "not a JUnit report"'
base; ck
check "spec-coverage/single-link-report-unchanged#exits-0 a report with one link is checked as before" '[ "$(stat -c %h "$root/reports/j.xml")" = 1 ] && rc_eq 0 && has "ok:"'

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
