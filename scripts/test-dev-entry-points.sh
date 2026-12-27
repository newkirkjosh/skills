#!/usr/bin/env bash
# Regression tests for dev's entry points (spec dev-routing, Development
# workflow entry points). Installs a copy of the catalog into a disposable
# checkout and HOME; needs git, no network, never touches installed links.
# The #contract-text checks only prove the shipped instructions still state a
# rule, not that an agent follows it.
# usage: scripts/test-dev-entry-points.sh   (ENTRY_ROOT overrides the catalog)
set -euo pipefail

root="${ENTRY_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
tmp="$(mktemp -d)" || exit 1
trap 'rm -rf "$tmp"' EXIT
pass=0
fail=0

check() { # name, command...
  local name="$1"
  shift
  if "$@"; then
    echo "ok   $name"
    pass=$((pass + 1))
  else
    echo "FAIL $name"
    fail=$((fail + 1))
  fi
}
says() { tr '\n' ' ' <"$1" | grep -qF -- "$2"; }

# Keep the caller's git environment and hooks away from the disposable checkout.
# shellcheck disable=SC2046
unset $(git rev-parse --local-env-vars)
export HOME="$tmp/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

mkdir -p "$HOME" "$tmp/catalog/scripts"
cp -R "$root/skills" "$tmp/catalog/skills"
cp "$root/scripts/install.sh" "$tmp/catalog/scripts/"
git -C "$tmp/catalog" init -q
bash "$tmp/catalog/scripts/install.sh" >/dev/null

# listing: one installed or cataloged entry name per line.
listing() { (cd "$1" && printf '%s\n' *); }
claude="$HOME/.claude/skills"
codex="$HOME/.agents/skills"
same_listings() {
  [ "$(listing "$claude")" = "$(listing "$codex")" ] &&
    [ "$(listing "$claude")" = "$(listing "$tmp/catalog/skills")" ]
}
present() { [ -f "$claude/$1/SKILL.md" ] && [ -f "$codex/$1/SKILL.md" ]; }
absent() { [ ! -e "$claude/$1" ] && [ ! -e "$codex/$1" ]; }
internal() { [ -f "$claude/dev/references/$1" ] && [ -f "$codex/dev/references/$1" ] && says "$claude/dev/SKILL.md" "references/$1"; }

check 'dev-routing/workflow-inventory#host-listings-match-the-catalog' same_listings
for name in dev learn github linear verify-change; do
  check "dev-routing/workflow-inventory#$name-is-a-skill" present "$name"
done
for name in team discovery cross-review spec-writer arch-review; do
  check "dev-routing/workflow-inventory#no-standalone-$name" absent "$name"
done
for file in playbook-team.md playbook-discovery.md playbook-review.md spec-writer.md arch-review.md; do
  check "dev-routing/workflow-inventory#dev-resolves-$file" internal "$file"
done

# Each helper states where its own run stops.
helper() { # name, boundary sentence
  check "dev-routing/standalone-helpers#contract-text-$1" says "$claude/$1/SKILL.md" "$2"
}
helper github 'It never starts `dev` or its `team` playbook'
helper linear 'Do not start a lifecycle or create unrelated artifacts; this skill ends at its report.'
helper verify-change "The run ends at its report; a later request doesn't inherit it."
helper learn 'Its rules end at its report: later requests do not inherit this workflow.'

lifecycle="$claude/dev/references/lifecycle.md"
learn="$claude/learn/SKILL.md"
check 'dev-routing/learn-handoff#contract-text-coordinator-writes-nothing' \
  says "$lifecycle" "It doesn't load \`learn\` or touch the learning inbox"
check 'dev-routing/learn-handoff#contract-text-report-then-learn' \
  says "$lifecycle" "first gives its full result and every lesson statement, its own and its coordinators', numbered in the report, then calls \`learn\` in note mode"
check 'dev-routing/final-only-handoff#contract-text-final-message-only' \
  says "$lifecycle" "Where nothing reaches the user before the final message"
check 'dev-routing/final-only-handoff#contract-text-unrecorded-without-learn' \
  says "$lifecycle" "don't call \`learn\`: end with the full result and the statements, say they are unrecorded, and the user runs \`/learn note\`"
check 'dev-routing/learn-handoff#contract-text-once-per-event' \
  says "$learn" 'Skip an event this session already recorded'
check 'dev-routing/learn-handoff#contract-text-caller-gets-note-only' \
  says "$learn" 'A calling workflow gets note mode only'
check 'dev-routing/learn-handoff#contract-text-nothing-without-a-lesson' \
  says "$lifecycle" 'With none, load nothing, read nothing and say nothing about it.'

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
