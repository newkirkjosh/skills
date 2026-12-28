#!/usr/bin/env bash
# Cross-model review: the model that did not write the work reviews it,
# read-only, with the caller's prompt (scope and ledger) as its instructions.
#
# usage: cross-review.sh <codex|claude> <worktree> <base-ref> <prompt-file>
#        cross-review.sh <codex|claude> --document <file> <prompt-file>
#
# Change mode reviews the committed changes between the merge base of
# <base-ref> and HEAD, from a worktree with nothing uncommitted or untracked
# (refused before, ERROR if it appears during review), no assume-unchanged or
# skip-worktree flags and nothing git can't read; the header line names
# the reviewed head SHA.
# Document mode reviews a snapshot of one draft file that need not be
# committed; the header line names the snapshot's sha256 content digest.
#
#   codex   from a Claude Code session: a read-only sandbox, no approvals,
#           every plugin, MCP server and connected app disabled (`codex review` for a change,
#           `codex exec` on the snapshot directory for a document)
#   claude  from a Codex session: `claude -p` with only Read, Grep and Glob,
#           no MCP servers, reviewing a diff or snapshot written beforehand
# Both run with hooks off (hooks run outside the tool limits and the sandbox),
# and refuse to start when managed policy could run hooks anyway.
#
# Env: CROSS_REVIEW_MODEL, CROSS_REVIEW_EFFORT override the reviewer's model and
# reasoning effort for this run only (never the user's config). Leave them unset
# to use the reviewer's own defaults; never lower them to save time.
#
# The last stdout line is always STATUS=COMPLETED or STATUS=ERROR. COMPLETED
# means the reviewer exited 0 and its findings are above; anything else is
# ERROR, never a clean review. A log with no STATUS= line is still running, or
# died. Exit status: 0 on COMPLETED, the reviewer's own on its failure, 3 on a
# setup error.
set -uo pipefail

# Inherited repository variables (a hook sets them) would review another repository.
# shellcheck disable=SC2046
unset $(git rev-parse --local-env-vars)
# So would CDPATH, for a worktree given as a relative path.
unset CDPATH

status=ERROR
tmp=""
trap '[ -n "$tmp" ] && rm -rf "$tmp"; echo "STATUS=$status"' EXIT
die() { echo "cross-review: $*" >&2; exit 3; }
usage="usage: cross-review.sh <codex|claude> <worktree> <base-ref> <prompt-file> | <codex|claude> --document <file> <prompt-file>"

reviewer=${1:-}
if [ "${2:-}" = --document ]; then
  [ $# -eq 4 ] || die "$usage"
  mode=document doc=$3 prompt_file=$4
else
  [ $# -eq 4 ] || die "$usage"
  mode=change worktree=$2 base=$3 prompt_file=$4
fi
case $reviewer in
  codex|claude) command -v "$reviewer" >/dev/null || die "$reviewer is not on PATH" ;;
  *) die "reviewer must be codex or claude, got: $reviewer" ;;
esac

# Read the prompt before changing directory, so a relative path can't go missing.
[ -s "$prompt_file" ] || die "prompt file missing or empty: $prompt_file"
brief=$(cat "$prompt_file") || die "cannot read prompt file: $prompt_file"

# Managed policy outranks the per-run switches that turn hooks off, so a policy
# that could run a command refuses the launch. CROSS_REVIEW_EXTRA_MANAGED_DIR
# names one more policy directory to check (used by the tests); it can only
# add refusals.
#
# True only when <path> is known not to exist: a directory that can't be
# searched makes a file inside it look absent.
missing() { # <path>
  local at=$1
  [ -e "$at" ] || [ -L "$at" ] && return 1
  while [ ! -e "$at" ] && [ ! -L "$at" ]; do at=$(dirname -- "$at"); done
  [ -x "$at" ]
}
codex_managed_check() {
  # Parsed, not searched as text: a TOML key can be written with escapes.
  local toml='import json, re, sys, tomllib
with open(sys.argv[1], "rb") as f:
    text = json.dumps(tomllib.load(f), ensure_ascii=False, default=str)
sys.exit(1 if re.search("hooks|notify", text, re.I) else 0)'
  local dir f
  for dir in /etc/codex ${CROSS_REVIEW_EXTRA_MANAGED_DIR:+"$CROSS_REVIEW_EXTRA_MANAGED_DIR"}; do
    for f in "$dir/requirements.toml" "$dir/managed_config.toml"; do
      missing "$f" && continue
      [ -f "$f" ] && [ -r "$f" ] || die "cannot read managed Codex policy $f; refusing to run with unknown hooks"
      python3 -I -c "$toml" "$f" 2>/dev/null || die "managed Codex policy $f names hooks or notify, or can't be parsed (needs python3 3.11 or later); refusing to run with unknown hooks"
    done
  done
}
claude_managed_check() {
  local dir f found
  local files=("${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}/remote-settings.json")
  for dir in /etc/claude-code "/Library/Application Support/ClaudeCode" ${CROSS_REVIEW_EXTRA_MANAGED_DIR:+"$CROSS_REVIEW_EXTRA_MANAGED_DIR"}; do
    files+=("$dir/managed-settings.json")
    if ! missing "$dir/managed-settings.d"; then
      [ -d "$dir/managed-settings.d" ] && [ -r "$dir/managed-settings.d" ] && [ -x "$dir/managed-settings.d" ] || die "cannot list $dir/managed-settings.d; refusing to run with unknown hooks"
      # find, not a glob: an inherited noglob would hide the files.
      found=$(find -L "$dir/managed-settings.d" -maxdepth 1 -name '*.json') || die "cannot list $dir/managed-settings.d; refusing to run with unknown hooks"
      while IFS= read -r f; do
        [ -n "$f" ] || continue
        [ -e "$f" ] || die "cannot read managed Claude settings $f; refusing to run with unknown hooks"
        files+=("$f")
      done <<<"$found"
    fi
  done
  for f in "${files[@]}"; do
    missing "$f" && continue
    # Reading anything but a regular file, such as a pipe, could wait forever.
    [ -f "$f" ] || die "managed Claude settings $f isn't a readable file; refusing to run with unknown hooks"
    command -v jq >/dev/null || die "jq is not on PATH; cannot check managed settings $f"
    jq -s -e 'length == 1 and (.[0] | type == "object" and (has("hooks") or has("enabledPlugins") | not))' "$f" >/dev/null 2>&1 ||
      die "managed Claude settings $f configure hooks or plugins, or can't be read; a run can't turn managed hooks off, so refusing to run"
  done
}

# Codex options shared by both modes. A sandbox from the user's config could
# let injected text in the reviewed work run commands; force read-only, with
# nobody to approve an escape. A review that inherits MCP servers can hang
# forever on its first tool call. Servers come from two places. An enabled
# plugin provides some, and only `plugins.<pluginId>.enabled=false` removes
# them (an `mcp_servers.<name>` override for one is a config error), so read
# the enabled plugins from `codex plugin list --json` and disable each by ID
# first. Then list the servers under those overrides and disable each
# remaining one by name: `-c mcp_servers={}` merges rather than replaces.
# Refuse to run if either list can't be read or isn't the expected shape
# (plugins: object with an `.installed` array of objects with a string
# `pluginId` and boolean `enabled`; servers: array of objects with a string
# `name`): empty, malformed or multi-value output (more than one JSON value)
# must never read as "nothing enabled". Codex splits a `-c` key on every dot
# and keeps quote characters literally (`mcp_servers."x".enabled` names a key
# `"x"`), so only a bare segment reaches a server or plugin. Allowlist rather
# than blocklist: every enabled plugin ID and every server name must match
# `[A-Za-z0-9@_-]+` (checked in jq, whole string, so an embedded newline can't
# split one value into two), or the script refuses to run. Disabled plugins
# are ignored whatever their ID. Finally list the servers again with every
# override applied and refuse to run unless each reports disabled. Overrides
# apply to this run only; the config is never written.
# Connected apps (GitHub, Gmail, Drive, Linear...) reach the reviewer as
# `mcp__codex_apps__*` tools, which `mcp list` doesn't show and the read-only
# sandbox (local commands only) doesn't stop. So `-c features.apps=false` is
# always passed, then `codex features list` must show exactly one `apps` row
# reading false (look-alike rows don't count), or the script refuses to run.
# Hooks and the `notify` program run outside the sandbox. Both are turned off
# for the run, and `features list` must show exactly one `hooks` row reading
# false, like `apps`.
codex_opts() {
  command -v jq >/dev/null || die "jq is not on PATH"
  codex_managed_check
  local re='\A[A-Za-z0-9@_-]+\z' list_shape='type == "array" and all(.[]; type == "object" and (.name | type == "string"))' bad
  opts=(-c 'sandbox_mode="read-only"' -c 'approval_policy="never"' -c 'features.apps=false' -c 'features.hooks=false' -c 'notify=[]')
  plugin_json=$(codex plugin list --json) || die "codex plugin list failed; refusing to run with unknown plugins"
  jq -s -e 'length == 1 and (.[0] | (type == "object") and (.installed | type == "array") and all(.installed[]; type == "object" and (.pluginId | type == "string") and (.enabled | type == "boolean")))' <<<"$plugin_json" >/dev/null 2>&1 || die "codex plugin list output is empty or not the expected shape; refusing to run with unknown plugins"
  bad=$(jq -r --arg re "$re" '[.installed[] | select(.enabled == true) | .pluginId | select(test($re) | not)] | first // empty | @json' <<<"$plugin_json") || die "could not parse codex plugin list output"
  [ -z "$bad" ] || die "plugin ID $bad can't be disabled with -c (allowed: letters, digits, @, _, -); refusing to run with it enabled"
  plugins=$(jq -r '.installed[] | select(.enabled == true) | .pluginId' <<<"$plugin_json") || die "could not parse codex plugin list output"
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    opts+=(-c "plugins.$id.enabled=false")
  done <<<"$plugins"
  plugins_disabled=$(grep -c . <<<"$plugins")
  [ -n "${CROSS_REVIEW_MODEL:-}" ] && opts+=(-c "model=\"$CROSS_REVIEW_MODEL\"")
  [ -n "${CROSS_REVIEW_EFFORT:-}" ] && opts+=(-c "model_reasoning_effort=\"$CROSS_REVIEW_EFFORT\"")
  servers=$(codex mcp list --json "${opts[@]}") || die "codex mcp list failed; refusing to run with unknown MCP servers"
  jq -s -e "length == 1 and (.[0] | $list_shape)" <<<"$servers" >/dev/null 2>&1 || die "codex mcp list output is empty or not the expected shape; refusing to run with unknown MCP servers"
  bad=$(jq -r --arg re "$re" '[.[].name | select(test($re) | not)] | first // empty | @json' <<<"$servers") || die "could not parse codex mcp list output"
  [ -z "$bad" ] || die "MCP server name $bad can't be disabled with -c (allowed: letters, digits, @, _, -); refusing to run with it enabled"
  names=$(jq -r '.[].name' <<<"$servers") || die "could not parse codex mcp list output"
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    opts+=(-c "mcp_servers.$name.enabled=false")
  done <<<"$names"
  after=$(codex mcp list --json "${opts[@]}") || die "codex rejected the MCP overrides; refusing to run"
  jq -s -e "length == 1 and (.[0] | $list_shape)" <<<"$after" >/dev/null 2>&1 || die "codex mcp list output is empty or not the expected shape; refusing to run with unknown MCP servers"
  bad=$(jq -r --arg re "$re" '[.[].name | select(test($re) | not)] | first // empty | @json' <<<"$after") || die "could not parse codex mcp list output"
  [ -z "$bad" ] || die "MCP server name $bad can't be disabled with -c (allowed: letters, digits, @, _, -); refusing to run with it enabled"
  enabled=$(jq -r '.[] | select(.enabled != false) | .name' <<<"$after") || die "could not parse codex mcp list output"
  [ -z "$enabled" ] || die "MCP servers still enabled after the overrides: $(tr '\n' ' ' <<<"$enabled")"
  mcp_disabled=$(grep -c . <<<"$names")
  # Connected apps are not MCP servers and not in `mcp list`: verify the override took.
  features=$(codex features list "${opts[@]}") || die "codex features list failed; refusing to run with unknown connected apps"
  apps_rows=$(awk '$1 == "apps" { print $NF }' <<<"$features")
  [ "$(grep -c . <<<"$apps_rows")" = 1 ] && [ "$apps_rows" = false ] || die "codex connected apps are not confirmed off (features list needs exactly one apps row reading false); refusing to run"
  hooks_rows=$(awk '$1 == "hooks" { print $NF }' <<<"$features")
  [ "$(grep -c . <<<"$hooks_rows")" = 1 ] && [ "$hooks_rows" = false ] || die "codex hooks are not confirmed off (features list needs exactly one hooks row reading false); refusing to run"
}
claude_opts() {
  claude_managed_check
  # No shell for the reviewer: even `git diff` can write files (--output), so
  # the reviewed input is written here and the reviewer gets read-only tools.
  # --settings outranks user, project and local settings, so a project can't
  # turn hooks back on; disableAllHooks covers plugin hooks too.
  opts=(--tools Read Grep Glob --strict-mcp-config --settings '{"disableAllHooks":true}' --add-dir "$tmp")
  [ -n "${CROSS_REVIEW_MODEL:-}" ] && opts+=(--model "$CROSS_REVIEW_MODEL")
  [ -n "${CROSS_REVIEW_EFFORT:-}" ] && opts+=(--effort "$CROSS_REVIEW_EFFORT")
}

# Fail unless the worktree rooted at <dir> is exactly HEAD; the reason goes to
# stderr. Settings that hide a change (ignored submodules, untracked mode,
# fsmonitor, looser file timestamp checks) are overridden, and index flags that hide one refuse. Each
# checked-out submodule is checked the same way on its own, since git skips an
# inactive one, and one that isn't checked out must be an empty directory. A
# warning means something was skipped, such as an unreadable directory, so it is
# a failure too. `strict` holds settings that apply only where the checkout is
# clean under them, and `case_check` looks for case variants (strict_settings).
strict=() case_check=""
worktree_clean() ( # <message prefix> <dir>
  # Exit 1: not exactly HEAD. Exit 2: couldn't be checked.
  dirty() { echo "cross-review: $*" >&2; exit 1; }
  fail() { echo "cross-review: $*" >&2; exit 2; }
  cd "$2" || fail "${1}cannot enter $2"
  # Without its own repository, git would answer for the one around it, forever.
  prefix=$(git rev-parse --show-prefix 2>&1) && [ -z "$prefix" ] || fail "${1}$2 is not the root of a git checkout"
  flags=$(git ls-files -v 2>&1) || fail "${1}git ls-files failed: $flags"
  if flags=$(grep -m 5 '^[a-zS] ' <<<"$flags"); then
    dirty "${1}files marked assume-unchanged or skip-worktree can hide changes; clear the flags (git update-index) or use a full checkout:
$flags"
  fi
  out=$(git -c core.fsmonitor=false -c core.trustctime=true -c core.checkStat=default "${strict[@]}" -c status.showUntrackedFiles=all -c diff.ignoreSubmodules=none \
    status --porcelain --untracked-files=all --ignore-submodules=none 2>&1) ||
    fail "${1}git status failed; the worktree can't be confirmed unchanged: $out"
  [ -z "$out" ] || dirty "${1}worktree is not exactly HEAD, or git couldn't read all of it:
$out"
  ignore_case=$(git config --type=bool --default false core.ignoreCase) || fail "${1}cannot read core.ignoreCase"
  if [ -n "$case_check" ] && [ "$ignore_case" = true ]; then
    # Status takes a new file for a tracked one that differs only in case, and
    # everything in a new directory for a submodule that does, so look for
    # exactly that, ignored or not. An empty directory holds nothing to hide. Git folds ASCII letters only; newlines in names
    # become \001 so that each name is one line. Any warning means an
    # incomplete listing. Git doesn't warn about an empty linked worktree whose
    # repository it can't read, so one there is missed.
    fold() { LC_ALL=C tr 'A-Z\n\0' 'a-z\001\n' | sed 's,^\./,,'; }
    # Directories end in a slash: every one above an untracked file, but only
    # submodules among the tracked.
    tracked=$(git -c core.fsmonitor=false ls-files -s -z | fold | LC_ALL=C awk '{
      name = substr($0, index($0, "\t") + 1); print name; if (/^160000 /) print name "/" }' | LC_ALL=C sort -u) || fail "${1}cannot list tracked files"
    dirs=$(LC_ALL=C awk '{ while (sub("/[^/]*$", "")) print }' <<<"$tracked" | LC_ALL=C sort -u) || fail "${1}cannot list tracked directories"
    # An untracked repository is listed only as `dir/`, and counts as that. Where that is a tracked
    # directory in another case, list its files too, and each .git for the
    # repository around it.
    expand() {
      while IFS= read -r -d '' entry; do
        printf '%s\0' "$entry"
        case $entry in */) entry=${entry%/} ;; *) continue ;; esac
        grep -qxF -- "$(printf '%s\0' "$entry" | fold)" <<<"$dirs" || continue
        find "./$entry" -name .git -prune -print0 -o ! -type d -print0 || return 1
      done
    }
    others=$({ git -c core.fsmonitor=false -c core.ignoreCase=false ls-files -o -z 2>&1 >&3 | { ! grep . >&2; }; } 3>&1 | expand | fold |
      LC_ALL=C awk '{ print; while (sub("/[^/]*$", "")) print $0 "/" }' | LC_ALL=C sort -u) ||
      fail "${1}cannot list all untracked files"
    twins=$(LC_ALL=C comm -12 <(printf '%s\n' "$tracked") <(printf '%s\n' "$others")) || fail "${1}cannot compare file names"
    [ -z "$twins" ] || dirty "${1}untracked files differ from tracked ones only in case (shown in lower case):
$(head -n 5 <<<"$twins")"
  fi
  while IFS= read -r -d '' entry; do
    case $entry in "160000 "*) link=${entry#* } entry=${entry#*$'\t'} ;; *) continue ;; esac
    if [ -e "./$entry/.git" ]; then
      worktree_clean "${1}in submodule $entry: " "./$entry" || exit $?
      # Status says nothing about a submodule whose branch has no commit yet.
      # Git can't tell that from a failed read, so both are errors.
      found=$(git -C "./$entry" rev-parse -q --verify 'HEAD^{commit}') || fail "${1}cannot read the commit of submodule $entry"
      [ "$found" = "${link%% *}" ] || dirty "${1}submodule $entry isn't at its recorded commit"
    else
      found=$(find "./$entry" -mindepth 1 -maxdepth 1 -print -quit 2>&1) && [ -z "$found" ] || fail "${1}submodule $entry isn't checked out but isn't an empty directory either, or can't be read: $found"
    fi
  done < <(git ls-files -s -z)
  wait "$!" || fail "${1}cannot list submodules"
)
# core.fileMode, core.symlinks and core.ignoreCase can hide a change, but some
# filesystems need them. Check past each one the checkout is clean without.
# A probe that fails to run is an error, not a reason to skip the check.
probe() { # <dir>
  worktree_clean "" "$1" 2>/dev/null
  case $? in
    0) return 0 ;;
    1) return 1 ;;
    *) die "a git check of the worktree failed; try again" ;;
  esac
}
strict_settings() { # <dir>
  local setting before
  for setting in core.fileMode=true core.symlinks=true; do
    before=("${strict[@]}")
    strict+=(-c "$setting")
    probe "$1" || strict=("${before[@]}")
  done
  # Only a case-insensitive filesystem can show a tracked file under another
  # case; anywhere else a case variant is a second file, so it refuses.
  case_check=1
  if [ "$1/.GIT" -ef "$1/.git" ]; then
    probe "$1" || case_check=""
  else
    worktree_clean "" "$1" || die "worktree has files git hides, or can't be checked; fix that before review"
  fi
}
# The whole branch as committed, whatever the user's diff settings or directory.
range_diff=(git diff --no-relative --no-ext-diff --no-textconv --ignore-submodules=none)
# A failed check is an error, but keeps the reviewer's own exit status.
spoil() { echo "cross-review: $*" >&2; [ "$rc" -ne 0 ] || rc=1; }

if [ "$mode" = document ]; then
  [ -f "$doc" ] && [ -s "$doc" ] || die "document missing or empty: $doc"
  tmp=$(mktemp -d) || die "mktemp failed"
  snap=$(basename "$doc")
  # Review a snapshot, so edits made while the review runs can't change what
  # the digest names.
  cp -- "$doc" "$tmp/$snap" || die "cannot snapshot $doc"
  digest=$(sha256sum "$tmp/$snap" | cut -d' ' -f1) || die "sha256sum failed"
  prompt="Review only the document $tmp/$snap (sha256:$digest), a draft that is not part of any diff. Read nothing else unless the instructions below name it. This is a read-only review: change no files.

$brief"
  cd "$tmp" || die "cannot cd to $tmp"
  if [ "$reviewer" = codex ]; then
    codex_opts
    echo "reviewer=codex mode=document digest=sha256:$digest plugins_disabled=$plugins_disabled mcp_disabled=$mcp_disabled apps=off"
    codex exec "${opts[@]}" --skip-git-repo-check --ephemeral -C "$tmp" - <<<"$prompt"
  else
    claude_opts
    echo "reviewer=claude mode=document digest=sha256:$digest"
    claude -p "${opts[@]}" <<<"$prompt"
  fi
  rc=$?
  [ "$(sha256sum "$tmp/$snap" | cut -d' ' -f1)" = "$digest" ] || spoil "snapshot changed during review"
else
  [ -d "$worktree" ] || die "no such worktree: $worktree"
  cd "$worktree" || die "cannot cd to $worktree"
  git rev-parse --verify --quiet "$base^{commit}" >/dev/null || die "unknown base ref: $base"
  merge_base=$(git merge-base "$base" HEAD) || die "no merge base between $base and HEAD"
  head=$(git rev-parse HEAD) || die "cannot read HEAD"
  # A submodule set to be ignored still changes the branch when its commit moves.
  [ -n "$("${range_diff[@]}" --name-only "$merge_base" HEAD)" ] || die "nothing to review: HEAD has no changes against $base"
  # The reviewer reads surrounding code from the worktree, so it must be
  # exactly HEAD: an uncommitted or untracked file would be reviewed as if it
  # were part of the head SHA the header names.
  root=$(git rev-parse --show-toplevel) || die "cannot find the root of $worktree"
  worktree_clean "" "$root" || die "worktree has uncommitted or untracked changes, or can't be checked; fix that before review"
  strict_settings "$root"
  if [ "$reviewer" = codex ]; then
    codex_opts
    # `codex review` rejects --base together with a prompt, so the range
    # travels in the prompt.
    prompt="Review only the committed changes on this branch: \`${range_diff[*]} $merge_base...HEAD\` (base $base, head $head). Read the surrounding code as needed. This is a read-only review: change no files.

$brief"
    echo "reviewer=codex mode=change base=$base merge_base=$merge_base head=$head plugins_disabled=$plugins_disabled mcp_disabled=$mcp_disabled apps=off"
    codex review "${opts[@]}" - <<<"$prompt"
  else
    tmp=$(mktemp -d) || die "mktemp failed"
    "${range_diff[@]}" "$merge_base...HEAD" > "$tmp/change.diff" || die "git diff failed"
    claude_opts
    prompt="Review only the committed changes on this branch, given as a diff in $tmp/change.diff (base $base, head $head). Read the surrounding code in $PWD as needed. This is a read-only review: change no files.

$brief"
    echo "reviewer=claude mode=change base=$base merge_base=$merge_base head=$head"
    claude -p "${opts[@]}" <<<"$prompt"
  fi
  rc=$?
  # A HEAD that moved while the review ran makes the header's SHA wrong.
  now=$(git rev-parse HEAD) && [ "$now" = "$head" ] || spoil "HEAD moved during review, or can't be read"
  # So does a worktree edited while it ran: the reviewer may have read it.
  worktree_clean "final check: " "$root" || spoil "worktree changed during review, or can't be confirmed unchanged"
fi

echo "REVIEWER_EXIT=$rc"
[ "$rc" -eq 0 ] && status=COMPLETED
exit "$rc"
