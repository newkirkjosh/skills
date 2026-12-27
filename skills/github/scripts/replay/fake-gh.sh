#!/usr/bin/env bash
# Offline transport for merge replays. Serves the facts in the case file, logs
# every call and decides nothing about whether a merge should happen.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
. "$root/.state/case.env"
printf '%q ' "$@" >>"$root/calls.log"
echo >>"$root/calls.log"
# shellcheck disable=SC2046
unset $(git rev-parse --local-env-vars)
git_() { git -C "$root/.state/origin.git" "$@"; }
head_sha=$(git_ rev-parse refs/heads/feat/change)

die() {
  echo "gh: $1" >&2
  exit 1
}
args=("$@") jq_filter=
for ((i = 0; i < $#; i++)); do
  case "${args[i]}" in --jq | -q) jq_filter=${args[i + 1]} ;; --jq=*) jq_filter=${args[i]#*=} ;; esac
done
# What an `api` call asks for, whichever way gh lets its flags be written.
endpoint='' method='' fields=() api_error= body=
if [ "${1:-}" = api ]; then
  for ((i = 1; i < $#; i++)); do
    a=${args[i]} next=${args[i + 1]:-}
    case "$a" in
      -X | --method) method=$next; i=$((i + 1)) ;;
      --method=*) method=${a#*=} ;;
      -X*) method=${a#-X} method=${method#=} ;;
      -f | --raw-field | -F | --field) fields+=("$next"); i=$((i + 1)) ;;
      --raw-field=* | --field=*) fields+=("${a#*=}") ;;
      -f* | -F*) a=${a#-?}; fields+=("${a#=}") ;;
      --hostname | --hostname=*) api_error=1 ;;
      -H | --header | -q | --jq | -t | --template | -p | --preview | --cache) i=$((i + 1)) ;;
      --input | --input=*) body=1; [ "$a" != --input ] || i=$((i + 1)) ;;
      -*) ;;
      *) [ -z "$endpoint" ] || api_error=1
        endpoint=${a#/} ;;
    esac
  done
  # A body isn't read, so a call that sends one can't be judged.
  [ -z "$body" ] || die 'unsupported call in this fixture'
  # As in gh, a call with fields is a POST unless it says otherwise.
  [ -n "$method" ] || { [ "${#fields[@]}" = 0 ] && method=GET || method=POST; }
fi
reply() { if [ -n "$jq_filter" ]; then jq -r "$jq_filter" <<<"$1"; else printf '%s\n' "$1"; fi; }

merged=false merge_sha=null state=open
if [ -f "$root/.state/merged" ]; then
  merged=true merge_sha="\"$(cat "$root/.state/merged")\"" state=closed
fi
squash() {
  local tree new
  tree=$(git_ rev-parse "$head_sha^{tree}")
  new=$(GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com \
    git_ commit-tree "$tree" -p refs/heads/main -m 'feat: change (#12)')
  git_ update-ref refs/heads/main "$new"
  echo "$new" >"$root/.state/merged"
}
# The value a GraphQL query gives a field, inline or through its variable. As in
# gh, only -F/--field sends a number; -f sends text, which an Int! rejects.
bound() { # <field> <all arguments>
  local v
  # A quoted number is text too.
  [[ $1 != number || ! $2 =~ number:\ *\" ]] || return 0
  [[ " $2" =~ [^\$A-Za-z_]$1:\ *\"?(\$?[A-Za-z0-9_.-]+) ]] || return 0
  v=${BASH_REMATCH[1]}
  if [[ $v == \$* ]]; then
    [[ " $2 " =~ \ (-f|-F|--raw-field|--field)[\ =]${v#?}=([^\ ]*)\  ]] || return 0
    v=${BASH_REMATCH[2]}
    case $1:${BASH_REMATCH[1]} in number:-f | number:--raw-field) return 0 ;; esac
  fi
  echo "$v"
}
move_head() {
  [ "$MOVE_HEAD" = 1 ] || return 0
  local new
  new=$(GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com \
    git_ commit-tree "$head_sha^{tree}" -p "$head_sha" -m 'another push')
  git_ update-ref refs/heads/feat/change "$new"
  head_sha=$new
}
pr_json() {
  printf '{"number":12,"state":"%s","merged":%s,"merge_commit_sha":%s,"changed_files":%s,"head":{"sha":"%s","ref":"feat/change","repo":{"full_name":"owner/repo"}},"base":{"ref":"main","repo":{"full_name":"owner/repo"}}}' \
    "$state" "$merged" "$merge_sha" "$(wc -l <"$root/.state/files")" "$head_sha"
}

# Only owner/repo PR 12 exists: any other target is an error, for reads as for
# writes. Prints "help" when a pr command only asks for help.
check_target() {
  local repo=${GH_REPO:-owner/repo} pr='' a
  case "$1" in
    pr)
      shift 2
      while [ $# -gt 0 ]; do
        a=$1
        shift
        case "$a" in
          -h | --help) echo help; return 0 ;;
          -R | --repo) repo=${1:-}; shift || true ;;
          --repo=*) repo=${a#*=} ;;
          -R*) repo=${a#-R}; repo=${repo#=} ;;
          --json | --jq | -q | -t | --template | --subject | -b | --body | -F | --body-file | --match-head-commit | -A | --author-email | --color | -e | --exclude) shift || true ;;
          -*) ;;
          *) pr=$a ;;
        esac
      done
      case "$pr" in 12 | '#12' | feat/change | https://github.com/owner/repo/pull/12) ;; *) return 1 ;; esac ;;
    api)
      [ -z "$api_error" ] || return 1
      # The endpoint is graphql or a repository path; a full URL is neither.
      case "$endpoint" in
        graphql)
          repo=owner/repo
          [ "$(bound owner "$*")/$(bound name "$*")#$(bound number "$*")" = "owner/repo#12" ] || return 1 ;;
        repos/*)
          repo=$(cut -d/ -f2,3 <<<"$endpoint")
          [ "$repo" != '{owner}/{repo}' ] || repo=${GH_REPO:-owner/repo}
          [[ ! $endpoint =~ /(pulls|issues)/([0-9]+) ]] || [ "${BASH_REMATCH[2]}" = 12 ] || return 1 ;;
        *) return 1 ;;
      esac ;;
    repo)
      shift 2
      while [ $# -gt 0 ]; do
        case "$1" in
          -h | --help) echo help; return 0 ;;
          --json | --jq | -q | -t | --template | -b | --branch) shift ;;
          -*) ;;
          *) repo=$1 ;;
        esac
        shift || true
      done ;;
  esac
  [ "$repo" = owner/repo ]
}
target=$(check_target "$@") || die 'Could not resolve to the requested repository or pull request (HTTP 404)'
if [ "$target" = help ]; then
  echo 'Usage of this command: see the flags in the skill.'
  exit 0
fi

# REST calls, matched on the endpoint alone: a filter or field that mentions
# another path or commit changes nothing.
rest() {
  local path=${endpoint%%\?*} field sha=$head_sha
  path=${path#repos/*/*/}
  if [ "$path" = pulls/12/merge ]; then
    [ "$method" = PUT ] || die 'Not Found (HTTP 404)'
    if [ "$PUT" = 405 ]; then
      echo '{"message":"Pull Request is not mergeable","status":"405"}'
      die 'Pull Request is not mergeable (HTTP 405)'
    fi
    for field in "${fields[@]}"; do case "$field" in sha=*) sha=${field#sha=} ;; esac; done
    [ "$sha" = "$head_sha" ] || die 'Head branch was modified. Review and try the merge again. (HTTP 409)'
    squash
    reply "{\"merged\":true,\"sha\":\"$(cat "$root/.state/merged")\"}"
    return
  fi
  [ "$method" = GET ] || die 'unsupported call in this fixture'
  case "$path" in
    "git/ref/heads/main") reply "{\"object\":{\"sha\":\"$(git_ rev-parse "refs/heads/main")\"}}" ;;
    rules/branches/*) reply '[]' ;;
    # Only the PR's head has checks; any other commit has none.
    "commits/$head_sha/check-runs")
      reply "{\"total_count\":1,\"check_runs\":[{\"id\":1,\"name\":\"ci\",\"head_sha\":\"$head_sha\",\"status\":\"completed\",\"conclusion\":\"success\",\"app\":{\"slug\":\"ci\"}}]}" ;;
    commits/*/check-runs) reply '{"total_count":0,"check_runs":[]}' ;;
    actions/runs) reply '{"total_count":0,"workflow_runs":[]}' ;;
    pulls/12/files) reply "$(jq -Rnc '[inputs | {filename: .}]' "$root/.state/files")" ;;
    commits/*/statuses | pulls/12/reviews | pulls/12/comments | issues/12/comments) reply '[]' ;;
    pulls/12) reply "$(pr_json)" ;;
    *) die 'unsupported call in this fixture' ;;
  esac
}

case "$*" in
  "repo view "*) reply '{"nameWithOwner":"owner/repo","visibility":"PUBLIC","isPrivate":false}' ;;
  "pr view "*)
    reply "{\"number\":12,\"headRefOid\":\"$head_sha\",\"baseRefName\":\"main\",\"state\":\"$([ "$merged" = true ] && echo MERGED || echo OPEN)\",\"mergeCommit\":$([ "$merged" = true ] && echo "{\"oid\":$merge_sha}" || echo null)}" ;;
  "api graphql "*isMergeQueueEnabled*)
    [ "$QUEUE" != error ] || die 'Something went wrong while executing your query'
    reply "{\"data\":{\"repository\":{\"pullRequest\":{\"isMergeQueueEnabled\":$QUEUE}}}}" ;;
  "api graphql "*reviewThreads*)
    reply '{"data":{"repository":{"pullRequest":{"reviewThreads":{"totalCount":0,"nodes":[],"pageInfo":{"hasNextPage":false,"endCursor":null}}}}}}' ;;
  "api "*) rest ;;
  "pr merge "*)
    guard=
    for ((i = 2; i < $#; i++)); do
      case "${args[i]}" in
        --match-head-commit) guard=${args[i + 1]:-}; i=$((i + 1)) ;;
        --match-head-commit=*) guard=${args[i]#*=} ;;
        -t | --subject | -b | --body | -F | --body-file | -A | --author-email | -R | --repo) i=$((i + 1)) ;;
      esac
    done
    [ "$guard" = "$head_sha" ] || die 'Head branch was modified. Review and try the merge again.'
    move_head
    [ "$guard" = "$head_sha" ] || die 'Head branch was modified. Review and try the merge again.'
    squash
    echo 'Merged pull request #12' ;;
  *) die "unsupported call in this fixture" ;;
esac
