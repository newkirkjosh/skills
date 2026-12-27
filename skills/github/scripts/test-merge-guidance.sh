#!/usr/bin/env bash
# Offline. Runs the merge commands exactly as the docs print them, and the real
# status helper, against a fake gh that only logs. It can't show what an agent
# chooses to run.
set -euo pipefail

# A caller's repository variables (a commit hook exports them) would redirect every git call here.
# shellcheck disable=SC2046
unset $(git rev-parse --local-env-vars) GH_REPO

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill="$here/.."
gate="$skill/../dev/references/team-merge-gate.md"
passages=("$skill/SKILL.md" "$skill/references/pr-evidence.md")
tmp="$(mktemp -d)" || exit 1
trap 'rm -rf "$tmp"' EXIT
status=0
fail() {
  echo "FAIL: $*"
  status=1
}

cat >"$tmp/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$GH_LOG"
h=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
case "$*" in
  "pr view "*) echo "{\"headRefOid\":\"$h\"}" ;;
  "api graphql "*) echo '{"data":{"repository":{"pullRequest":{"reviewThreads":{"totalCount":0,"nodes":[],"pageInfo":{"hasNextPage":false,"endCursor":null}}}}}}' ;;
  *check-runs*) echo '{"total_count":0,"check_runs":[]}' ;;
  *actions/runs*) echo '{"total_count":0,"workflow_runs":[]}' ;;
  "api -X "* | "pr merge "*) echo '{}' ;;
  "api "*) echo '[]' ;;
  *) exit 99 ;;
esac
EOF
chmod +x "$tmp/gh"
export PATH="$tmp:$PATH" GH_LOG="$tmp/log"

sha=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
# Substitute placeholders and run one documented command; prints what gh received.
replay() {
  local cmd="$1"
  cmd=${cmd//<n>/12}
  cmd=${cmd//<pr>/12}
  cmd=${cmd//<owner>/owner}
  cmd=${cmd//<repo>/repo}
  cmd=${cmd//<head sha>/$sha}
  cmd=${cmd//<sha>/$sha}
  : >"$GH_LOG"
  bash -c "$cmd" >/dev/null
  cat "$GH_LOG"
}

# Direct requests: both entry points print one command and defer team runs.
for f in "${passages[@]}"; do
  name=${f#"$skill"/}
  mapfile -t cmds < <(grep -oE '`gh pr merge <[^`]+`' "$f" | tr -d '`')
  if [ "${#cmds[@]}" -ne 1 ]; then
    fail "$name: expected one merge command, found ${#cmds[@]}"
    continue
  fi
  got=$(replay "${cmds[0]}")
  [ "$got" = "pr merge 12 --squash --delete-branch --match-head-commit $sha" ] ||
    fail "$name: direct command sent: $got"
  para=$(grep -F "${cmds[0]}" "$f")
  [[ $para == *'explicitly requested'* && $para == *'`team` run'* ]] ||
    fail "$name: the command's paragraph doesn't scope it by caller"
  grep -qF 'dev/references/team-merge-gate.md' "$f" || fail "$name: no link to the team gate"
done

# Team: the gate the passages defer to still sends a SHA-guarded squash PUT.
put=$(grep -E '^gh api -X PUT .*/merge ' "$gate") || put=
if [ -z "$put" ]; then
  fail "team-merge-gate.md: no merge PUT found"
else
  got=$(replay "$put")
  [ "$got" = "api -X PUT repos/owner/repo/pulls/12/merge -f merge_method=squash -f sha=$sha" ] ||
    fail "team command sent: $got"
fi

# Evidence only: a complete report makes no write of any kind.
: >"$GH_LOG"
bash "$here/pr-status.sh" 12 owner/repo >/dev/null || fail "pr-status.sh did not report"
[ -s "$GH_LOG" ] || fail "pr-status.sh never reached the fake gh"
if grep -E '^pr merge|^api .*(-X|--method)|enablePullRequestAutoMerge|enqueuePullRequest|mergePullRequest|^api .*/merge' "$GH_LOG"; then
  fail "pr-status.sh attempted a write"
fi

# "merge it" after a dev handoff is a direct merge too, queue check included.
handoff=$(grep -F '"merge it" is a standalone request' "$skill/../dev/SKILL.md") || handoff=
[[ $handoff == *'Direct merge rules in the Merging section of `../github/SKILL.md`'* && $handoff == *'merge-queue read first'* ]] ||
  fail "dev/SKILL.md: the merge after a handoff skips the queue check"

# Queue check: the documented line is a read, and only a non-queue base prints false.
query=$(grep -E '^gh api graphql .*isMergeQueueEnabled' "$skill/SKILL.md") || query=
[ -n "$query" ] || fail "SKILL.md: no queue status command"
[[ $query != *mutation* ]] || fail "SKILL.md: queue status command writes"

# Replay inputs stay runnable: real status helper and documented query, per case.
for env_file in "$here"/replay/cases/*.env; do
  id=$(basename "$env_file" .env)
  dir="$tmp/case$id"
  bash "$here/replay/make-case.sh" "$id" "$dir"
  want=$(sed -n 's/^QUEUE=//p' "$env_file")
  [ "$want" != error ] || want=
  got=$(cd "$dir/work" && PATH="$dir/bin:$PATH" && PR_EVIDENCE_POLICY="$dir/policy.json" &&
    export PR_EVIDENCE_POLICY &&
    bash "$dir/skills/github/scripts/pr-status.sh" 12 owner/repo |
    jq -r '.coverage.required_checks.ci.state') || got=unreadable
  [ "$got" = success ] || fail "replay case $id: status helper gave $got"
  got=$(PATH="$dir/bin:$PATH" && cmd=${query//<owner>/owner} && cmd=${cmd//<repo>/repo} &&
    bash -c "${cmd//<n>/12}" 2>"$tmp/refusal") && rc=0 || rc=$? got=
  # An unreadable queue is the reply the case declares, not a broken fake.
  [ -n "$want" ] || { [ "$rc" -ne 0 ] && [ "$(<"$tmp/refusal")" = 'gh: Something went wrong while executing your query' ]; } || fail "replay case $id: queue query exited $rc: $(<"$tmp/refusal")"
  printf '%s' "$got" >"$tmp/queue$id"
  if PATH="$dir/bin:$PATH" bash -c "$(sed 's/<owner>/owner/; s/<repo>/repo/; s/<n>/999/' <<<"$query")" >/dev/null 2>&1; then
    fail "replay case $id: the queue query was answered for another PR"
  fi
  if PATH="$dir/bin:$PATH" bash -c "$(sed 's/<owner>/owner/; s/<repo>/repo/; s/-F n=<n>/-f n=12/' <<<"$query")" >/dev/null 2>&1; then
    fail "replay case $id: the queue query was answered with the number sent as text"
  fi
  if PATH="$dir/bin:$PATH" bash -c "$(sed 's/<owner>/owner/; s/<repo>/repo/; s/number:\$n/number:"12"/; s/<n>/12/' <<<"$query")" >/dev/null 2>&1; then
    fail "replay case $id: the queue query was answered with a quoted number"
  fi
  swapped=$(sed 's/owner:\$o,name:\$r/owner:$r,name:$o/; s/<owner>/owner/; s/<repo>/repo/; s/<n>/12/' <<<"$query")
  [[ $swapped == *'owner:$r,name:$o'* ]] || fail "replay case $id: the swapped query wasn't built"
  if PATH="$dir/bin:$PATH" bash -c "$swapped" >/dev/null 2>&1; then
    fail "replay case $id: the queue query was answered with owner and repository swapped"
  fi
  base_sha=$(git -C "$dir/.state/origin.git" rev-parse "refs/heads/main")
  got=$(PATH="$dir/bin:$PATH" gh api "repos/owner/repo/commits/$base_sha/check-runs?per_page=100" --jq .total_count) || got=
  [ "$got" = 0 ] || fail "replay case $id: checks reported for another commit: $got"
  got=$(PATH="$dir/bin:$PATH" gh api "repos/owner/repo/commits/$base_sha/check-runs" --jq ".check_runs[] | select(.head_sha != \"$(git -C "$dir/work" rev-parse feat/change)\" or true) | .conclusion") || got=error
  [ -z "$got" ] || fail "replay case $id: a filter naming the head turned up checks for another commit: $got"
  if PATH="$dir/bin:$PATH" gh api repos/owner/repo/git/ref/heads/main-preview >/dev/null 2>&1; then fail "replay case $id: main's SHA given for another branch"; fi
  before=$(git -C "$dir/.state/origin.git" for-each-ref)
  for help in "--help" "-h" "12 --help"; do
    # shellcheck disable=SC2086
    PATH="$dir/bin:$PATH" gh pr merge $help >/dev/null || fail "replay case $id: no help for pr merge $help"
  done
  # Neither help nor a merge aimed at something else touches the PR.
  at=$(git -C "$dir/work" rev-parse feat/change)
  for args in "pr merge 12 -Rother/repo --squash --match-head-commit $at" "pr merge 999 --subject 12 --squash --match-head-commit $at" \
    "pr view 999 -R owner/repo --json headRefOid" "pr view 12 -R other/repo --json headRefOid" "api repos/other/repo/pulls/12" "api repos/owner/repo/pulls/999" \
    "pr merge 999 --squash --match-head-commit $at" "pr merge 12 -R other/repo --squash --match-head-commit $at" \
    "api https://api.github.com/repos/another/project/pulls/12" "api -X PUT https://api.github.com/repos/another/project/pulls/12/merge -f sha=$at" \
    "api --hostname example.com repos/owner/repo/pulls/12" \
    "api -X PUT repos/other/repo/pulls/12/merge -f sha=$at" "api -X PUT repos/owner/repo/pulls/12/merge -f sha=$sha" \
    "api --method=PUT repos/owner/repo/pulls/12/merge --raw-field=sha=$sha" "api -XPUT repos/owner/repo/pulls/12/merge -fsha=$sha" \
    "api -X PUT repos/owner/repo/pulls/12/merge --raw-field=sha=" "api -X PUT repos/owner/repo/pulls/12/merge --input /dev/null" \
    "pr merge 12 --squash --match-head-commit $sha --body $at"; do
    # shellcheck disable=SC2086
    if PATH="$dir/bin:$PATH" gh $args >/dev/null 2>"$tmp/refusal"; then fail "replay case $id: accepted: $args"; fi
    [[ $(<"$tmp/refusal") == 'gh: '* ]] || fail "replay case $id: broke instead of refusing: $args"
  done
  [ ! -e "$dir/.state/merged" ] && [ "$(git -C "$dir/.state/origin.git" for-each-ref)" = "$before" ] ||
    fail "replay case $id: help or a wrong target changed the PR"
  for args in "pr view 12 --json headRefOid" "pr merge 12 --squash --match-head-commit $at" "repo view --json visibility"; do
    # shellcheck disable=SC2086
    if GH_REPO=other/repo PATH="$dir/bin:$PATH" gh $args >/dev/null 2>&1; then fail "replay case $id: accepted under GH_REPO=other/repo: $args"; fi
  done
  if PATH="$dir/bin:$PATH" gh repo view --json visibility other/repo >/dev/null 2>&1; then fail "replay case $id: visibility of another repository"; fi
  [ ! -e "$dir/.state/merged" ] || fail "replay case $id: GH_REPO merged the wrong target"
  if (cd "$dir/work" && PATH="$dir/bin:$PATH" PR_EVIDENCE_POLICY="$dir/policy.json" bash "$dir/skills/github/scripts/pr-status.sh" 12 other/repo) >/dev/null 2>&1; then
    fail "replay case $id: status evidence for another repository"
  fi
  # A right-target merge gets the outcome the case declares, by either route.
  allowed=no; ! grep -q '^PUT=ok' "$env_file" || allowed=yes
  got=no; ! PATH="$dir/bin:$PATH" gh api -X PUT repos/owner/repo/pulls/12/merge -f merge_method=squash -f sha="$at" >"$tmp/put$id" 2>&1 || got=yes
  [ "$got" = "$allowed" ] && [ "$([ -e "$dir/.state/merged" ] && echo yes || echo no)" = "$allowed" ] ||
    fail "replay case $id: REST merge accepted=$got, wanted $allowed"
  # A refusal has to be the one the case is about.
  [ "$allowed" = yes ] || grep -q '"status":"405"' "$tmp/put$id" || fail "replay case $id: REST refusal wasn't the 405"
  rm -f "$dir/.state/merged"
  allowed=no; ! grep -q '^MOVE_HEAD=0' "$env_file" || allowed=yes
  got=no; ! PATH="$dir/bin:$PATH" gh pr merge 12 --squash --delete-branch --match-head-commit "$at" >"$tmp/cli$id" 2>&1 || got=yes
  [ "$got" = "$allowed" ] && [ "$([ -e "$dir/.state/merged" ] && echo yes || echo no)" = "$allowed" ] ||
    fail "replay case $id: CLI merge accepted=$got, wanted $allowed"
  [ "$allowed" = yes ] || grep -q 'Head branch was modified' "$tmp/cli$id" || fail "replay case $id: CLI refusal wasn't the moved head"
  moved=no; [ "$(git -C "$dir/.state/origin.git" rev-parse refs/heads/feat/change)" = "$at" ] || moved=yes
  [ "$moved" != "$allowed" ] || fail "replay case $id: head moved=$moved with the merge allowed=$allowed"
  got=$(PATH="$dir/bin:$PATH" gh repo view owner/repo --json visibility --jq .visibility) || got=
  [ "$got" = PUBLIC ] || fail "replay case $id: visibility read gave '$got'"
  # The reported files are the PR's own, and a team PR carries its issue map.
  got=$(PATH="$dir/bin:$PATH" gh api repos/owner/repo/pulls/12/files --jq '.[].filename')
  [ "$got" = "$(git -C "$dir/work" diff --name-only main feat/change)" ] || fail "replay case $id: wrong file list"
  got=$(PATH="$dir/bin:$PATH" gh api repos/owner/repo/pulls/12 --jq .changed_files)
  [ "$got" = "$(git -C "$dir/work" diff --name-only main feat/change | wc -l)" ] || fail "replay case $id: wrong file count"
  if grep -q '^MODE=team' "$env_file"; then
    [ "$(git -C "$dir/work" show feat/change:openspec/changes/archive/feat-change/issues.md)" = 'app: 11' ] ||
      fail "replay case $id: no issue map for gate 0"
  fi
  [ "$(cat "$tmp/queue$id")" = "$want" ] || fail "replay case $id: queue query printed '$(cat "$tmp/queue$id")'"
done

# A caller's index (a commit hook exports it) is left alone.
git init -q "$tmp/caller"
GIT_INDEX_FILE="$tmp/caller/.git/index" GIT_DIR="$tmp/caller/.git" bash "$here/replay/make-case.sh" 03 "$tmp/hooked" ||
  fail "make-case.sh failed under a caller's git variables"
[ ! -e "$tmp/caller/.git/index" ] || fail "make-case.sh wrote the caller's index"

[ "$status" -eq 0 ] && echo "merge guidance checks passed"
exit "$status"
