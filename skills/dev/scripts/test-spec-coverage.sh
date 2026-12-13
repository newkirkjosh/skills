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

# junit FILE "name|status"...  status: pass | skip | fail | error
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
junit "$root/reports/j.xml" "a/b-c#k lookalike|fail" "a/b#kk lookalike|fail" "a/b#k_x lookalike|fail" "a/b#k exact|pass" "a/b#k. punct|pass"; ck
check "check: exact token passes beside failing lookalikes" 'rc_eq 0'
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
base; mkdir -p "$root/spec-empty"; : > "$root/tests/a.txt"; run check --spec spec-empty --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: an empty --spec directory exits 2 and names it" 'rc_eq 2 && has spec-empty && lacks "ok:"'
base; mkdir -p "$root/spec-none/cap"; printf '# cap Specification\n\n## Requirements\n' > "$root/spec-none/cap/spec.md"; : > "$root/tests/a.txt"
run check --spec spec-none --sources 'tests/*.txt' --reports reports/j.xml --not-before "$nb"
check "check: a --spec directory whose specs hold no scenario exits 2 and names it" 'rc_eq 2 && has spec-none && lacks "ok:"'

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
