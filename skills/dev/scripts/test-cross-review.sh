#!/usr/bin/env bash
# Tests for cross-review.sh, using a real throwaway git repository with codex
# and claude stubbed on PATH. No network.
# usage: bash test-cross-review.sh   (needs bash, git, jq, sha256sum, timeout and python3 3.11 or later)
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
pass=0 fail=0
check() { if eval "$2"; then pass=$((pass + 1)); echo "ok   $1"; else fail=$((fail + 1)); echo "FAIL $1"; fi; }
# A caller's repository variables (a hook sets them) must not redirect fixtures.
unset $(git rev-parse --local-env-vars)
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
# Seed a hostile scratch global config so the isolation checks also catch a
# removed export on clean CI runners. Never read or change the real user's config.
export HOME="$work/config-home" XDG_CONFIG_HOME="$work/config-home/xdg"
mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$work/hooks"
unset GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
printf '#!/usr/bin/env bash\nexit 1\n' > "$work/hooks/pre-commit"
chmod +x "$work/hooks/pre-commit"
git config --file "$HOME/.gitconfig" commit.gpgsign true
git config --file "$HOME/.gitconfig" gpg.format openpgp
git config --file "$HOME/.gitconfig" gpg.program /bin/false
git config --file "$HOME/.gitconfig" user.signingkey fixture
git config --file "$HOME/.gitconfig" core.hooksPath "$work/hooks"

# Ignore the user's global and system git config, so no fixture commit signs,
# runs a global hook or needs a configured identity: unattended runs never wait on a signing agent.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

# Repository: base commit, then a change commit.
repo="$work/repo"
git init -q -b main "$repo"
echo one > "$repo/a.txt"; git -C "$repo" add a.txt; git -C "$repo" commit -q -m base
base=$(git -C "$repo" rev-parse HEAD)
echo two > "$repo/b.txt"; git -C "$repo" add b.txt; git -C "$repo" commit -q -m change
head=$(git -C "$repo" rev-parse HEAD)

# Each stub records its arguments, stdin and working directory, and exits with
# $STUB_RC. STUB_TOUCH names a file the stub appends to while "reviewing".
# `codex mcp list` models how codex applies `-c` overrides: the key splits on
# every dot with quotes kept literally, a key into an unknown server is a
# config error, and a server is disabled only by `mcp_servers.<name>.enabled=false`.
# MCP_NAMES lists the configured servers, `|`-separated; MCP_IGNORE=1 makes it
# ignore the overrides; REAL_CODEX hands `mcp list` and `plugin list` to an
# installed codex. Plugins model codex 0.172: PLUGINS lists enabled plugin IDs
# and PLUGINS_OFF disabled ones (`|`-separated). Each enabled plugin adds a
# server named like the ID before the `@`, which `mcp list` shows unless
# `plugins.<id>.enabled=false` is given; an `mcp_servers.<name>` override for
# such a server is a config error, as in codex. PLUGIN_LIST_FAIL=1 makes
# `plugin list` exit non-zero, PLUGIN_LIST_GARBAGE=1 makes it print non-JSON.
# PLUGIN_LIST_RAW, when set (even empty), is printed verbatim by `plugin list`
# with exit 0. MCP_RAW does the same for `mcp list` before any server override
# is given (the first list) and MCP_RAW_FINAL for the re-list under overrides.
# `codex features list` models codex 0.172 rows (`<name> <stage words> <bool>`):
# `apps` reads true unless `-c features.apps=false` is given, with look-alike
# rows (`apps_early_resource_discovery`, `enable_mcp_apps`) always false.
# FEATURES_IGNORE=1 ignores the override, FEATURES_FAIL=1 exits non-zero,
# FEATURES_RAW (even empty) is printed verbatim with exit 0. The `hooks` row
# reads true unless `-c features.hooks=false` is given; HOOKS_IGNORE=1 ignores it.
# An override only counts as the value of -c.
passed() { grep -A1 -x -- -c "$work/codex.args" | grep -x -- "$1" > /dev/null; }
stubs="$work/bin"
mkdir -p "$stubs"
export STUB_WORK="$work"
for tool in codex claude; do
  sed "s/@TOOL@/$tool/g" > "$stubs/$tool" <<'EOF'
#!/usr/bin/env bash
if [ "$1 $2" = "plugin list" ]; then
  [ -n "${PLUGIN_LIST_FAIL:-}" ] && exit 1
  [ -n "${REAL_CODEX:-}" ] && exec "$REAL_CODEX" "$@"
  [ -n "${PLUGIN_LIST_GARBAGE:-}" ] && { echo "not json"; exit 0; }
  [ "${PLUGIN_LIST_RAW+x}" ] && { printf '%s' "$PLUGIN_LIST_RAW"; exit 0; }
  {
    IFS='|' read -r -a on <<<"${PLUGINS:-}"
    for id in "${on[@]}"; do [ -n "$id" ] && jq -cn --arg id "$id" '{pluginId: $id, name: ($id | split("@")[0]), enabled: true}'; done
    IFS='|' read -r -a no <<<"${PLUGINS_OFF:-}"
    for id in "${no[@]}"; do [ -n "$id" ] && jq -cn --arg id "$id" '{pluginId: $id, name: ($id | split("@")[0]), enabled: false}'; done
  } | jq -s '{installed: .}'
  exit 0
fi
if [ "$1 $2" = "features list" ]; then
  [ -n "${FEATURES_FAIL:-}" ] && exit 1
  [ -n "${REAL_CODEX:-}" ] && exec "$REAL_CODEX" "$@"
  [ "${FEATURES_RAW+x}" ] && { printf '%s' "$FEATURES_RAW"; exit 0; }
  apps=true
  hooks=true prev=""
  for a in "$@"; do
    [ "$prev $a" = "-c features.apps=false" ] && [ -z "${FEATURES_IGNORE:-}" ] && apps=false
    [ "$prev $a" = "-c features.hooks=false" ] && [ -z "${HOOKS_IGNORE:-}" ] && hooks=false
    prev=$a
  done
  printf '%-40s %-18s %s\n' hooks stable "$hooks"
  printf '%-40s %-18s %s\n' apps_early_resource_discovery "under development" false \
    apps stable "$apps" enable_mcp_apps "under development" false
  exit 0
fi
if [ "$1 $2" = "mcp list" ]; then
  [ -n "${MCP_FAIL:-}" ] && exit 1
  [ -n "${REAL_CODEX:-}" ] && exec "$REAL_CODEX" "$@"
  has_ov=""; for a in "$@"; do case $a in mcp_servers.*) has_ov=1 ;; esac; done
  [ -z "$has_ov" ] && [ "${MCP_RAW+x}" ] && { printf '%s' "$MCP_RAW"; exit 0; }
  [ -n "$has_ov" ] && [ "${MCP_RAW_FINAL+x}" ] && { printf '%s' "$MCP_RAW_FINAL"; exit 0; }
  IFS='|' read -r -a names <<<"${MCP_NAMES:-alpha|beta-2}"
  IFS='|' read -r -a plugins <<<"${PLUGINS:-}"
  off=() offp=()
  shift 2
  while [ $# -gt 0 ]; do
    if [ "$1" = -c ] && [ -z "${MCP_IGNORE:-}" ]; then
      key=${2%%=*} val=${2#*=}
      IFS=. read -r -a part <<<"$key"
      if [ "${part[0]}" = mcp_servers ]; then
        known=""; for n in "${names[@]}"; do [ "$n" = "${part[1]}" ] && known=1; done
        [ -n "$known" ] || { echo "invalid transport in mcp_servers.${part[1]}" >&2; exit 1; }
        [ "${#part[@]}" -eq 3 ] && [ "${part[2]}" = enabled ] && [ "$val" = false ] && off+=("${part[1]}")
      fi
      [ "${part[0]}" = plugins ] && [ "${#part[@]}" -eq 3 ] && [ "${part[2]}" = enabled ] && [ "$val" = false ] && offp+=("${part[1]}")
      shift 2
    else
      shift
    fi
  done
  for n in "${names[@]}"; do
    e=true; for o in "${off[@]}"; do [ "$o" = "$n" ] && e=false; done
    jq -cn --arg n "$n" --argjson e "$e" '{name: $n, enabled: $e}'
  done > "$STUB_WORK/servers.jsonl"
  for id in "${plugins[@]}"; do
    [ -n "$id" ] || continue
    gone=""; for o in "${offp[@]}"; do [ "$o" = "$id" ] && gone=1; done
    [ -n "$gone" ] || jq -cn --arg n "${id%%@*}" '{name: $n, enabled: true}' >> "$STUB_WORK/servers.jsonl"
  done
  jq -s . "$STUB_WORK/servers.jsonl"
  exit 0
fi
printf '%s\n' "$@" > "$STUB_WORK/@TOOL@.args"
pwd > "$STUB_WORK/@TOOL@.pwd"
cat > "$STUB_WORK/@TOOL@.stdin"
[ -n "${STUB_TOUCH:-}" ] && echo edited >> "$STUB_TOUCH"
[ -n "${STUB_COMMIT:-}" ] && git -C "$STUB_COMMIT" commit -q --allow-empty -m moved
echo "review text"
exit "${STUB_RC:-0}"
EOF
  chmod +x "$stubs/$tool"
done
echo "brief: only the empty state" > "$work/brief.md"
cr() { PATH="$stubs:$PATH" bash "$here/cross-review.sh" "$@" > "$work/out" 2> "$work/err"; echo $? > "$work/rc"; }
rc() { cat "$work/rc"; }
last() { tail -n 1 "$work/out"; }

# Change mode.
cr codex "$repo" "$base" "$work/brief.md"
check "codex: completes" '[ "$(rc)" = 0 ] && [ "$(last)" = STATUS=COMPLETED ]'
check "codex: header names the reviewed head" 'grep -q "mode=change .*head=$head" "$work/out"'
check "codex: disables every MCP server with a bare key codex resolves" 'passed "mcp_servers.alpha.enabled=false" && passed "mcp_servers.beta-2.enabled=false" && grep -q "mcp_disabled=2" "$work/out"'
MCP_NAMES='alpha|beta.svc' cr codex "$repo" "$base" "$work/brief.md"
check "codex: refuses a server name -c can't address" '[ "$(rc)" = 3 ] && grep -q "beta.svc" "$work/err" && [ "$(last)" = STATUS=ERROR ]'
rm -f "$work/codex.args"
MCP_IGNORE=1 cr codex "$repo" "$base" "$work/brief.md"
check "codex: refuses when a server stays enabled after the overrides" '[ "$(rc)" = 3 ] && grep -q "still enabled" "$work/err" && [ ! -e "$work/codex.args" ]'
real=$(PATH=$(sed "s#$stubs:##" <<<"$PATH") command -v codex || true)
if [ -n "$real" ]; then
  # The installed codex, in a throwaway CODEX_HOME: the user's config is never read.
  home="$work/codex-home"; mkdir -p "$home"
  printf '%s\n' '[mcp_servers.alpha]' 'command = "true"' '[mcp_servers."beta-2"]' 'command = "true"' > "$home/config.toml"
  # No plugins in the throwaway home, so only the configured servers are disabled.
  rm -f "$work/codex.args"
  (cd "$work" && CODEX_HOME="$home" REAL_CODEX="$real" cr codex "$repo" "$base" "$work/brief.md")
  check "codex: the installed codex reports every server disabled under the overrides" '[ "$(rc)" = 0 ] && [ "$(last)" = STATUS=COMPLETED ] && grep -q "mcp_disabled=2" "$work/out"'
else
  echo "skip installed-codex MCP check (codex not on PATH)"
fi
# Mandatory assertions must not depend on the optional installed CLI check.
cr codex "$repo" "$base" "$work/brief.md"
check "codex: runs codex review" '[ "$(head -n 1 "$work/codex.args")" = review ]'
check "codex: no --base (codex rejects it with a prompt)" '! grep -qx -- "--base" "$work/codex.args"'
check "codex: prompt carries the range and the brief" 'grep -q "git diff --no-relative --no-ext-diff --no-textconv --ignore-submodules=none $base...HEAD" "$work/codex.stdin" && grep -q "only the empty state" "$work/codex.stdin"'
check "codex: no model override unless asked" '! grep -q "^model=" "$work/codex.args"'
check "codex: forces a read-only sandbox" 'passed "sandbox_mode=\"read-only\"" && passed "approval_policy=\"never\""'
CROSS_REVIEW_EFFORT=high cr codex "$repo" "$base" "$work/brief.md"
check "codex: effort override per run" 'passed "model_reasoning_effort=\"high\""'
MCP_FAIL=1 cr codex "$repo" "$base" "$work/brief.md"
check "codex: refuses when MCP list fails" '[ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ]'
STUB_RC=2 cr codex "$repo" "$base" "$work/brief.md"
check "a failed reviewer is ERROR, never COMPLETED" '[ "$(rc)" = 2 ] && grep -qx REVIEWER_EXIT=2 "$work/out" && [ "$(last)" = STATUS=ERROR ]'
(cd "$work" && PATH="$stubs:$PATH" bash "$here/cross-review.sh" codex "$repo" "$base" brief.md > "$work/out" 2> "$work/err"; echo $? > "$work/rc")
check "relative prompt path resolves from the caller" '[ "$(rc)" = 0 ] && grep -q "only the empty state" "$work/codex.stdin"'

# Plugin-provided MCP servers: an enabled Codex plugin adds a server that
# `-c mcp_servers.<name>.enabled=false` can't reach; only the plugin's own
# `plugins.<pluginId>.enabled=false` removes it.
plug='linear@claude-plugins-official|gmail@openai-curated-remote'
rm -f "$work/codex.args"
PLUGINS="$plug" cr codex "$repo" "$base" "$work/brief.md"
check "plugin: a plugin-provided server no longer blocks the review" '[ "$(rc)" = 0 ] && [ "$(last)" = STATUS=COMPLETED ] && ! grep -q "codex rejected" "$work/err"'
check "plugin: each enabled plugin is disabled by its bare ID" 'passed "plugins.linear@claude-plugins-official.enabled=false" && passed "plugins.gmail@openai-curated-remote.enabled=false"'
check "plugin: a plugin-provided server is not addressed by server name" '! grep -q "mcp_servers.linear" "$work/codex.args" && ! grep -q "mcp_servers.gmail" "$work/codex.args"'
check "plugin: configured servers are still disabled by name" 'passed "mcp_servers.alpha.enabled=false" && passed "mcp_servers.beta-2.enabled=false"'
check "plugin: the header reports the plugins disabled" 'grep -q "plugins_disabled=2" "$work/out" && grep -q "mcp_disabled=2" "$work/out"'
cr codex "$repo" "$base" "$work/brief.md"
check "plugin: no plugins installed reports plugins_disabled=0" '[ "$(rc)" = 0 ] && grep -q "plugins_disabled=0" "$work/out" && ! grep -q "^plugins\." "$work/codex.args"'
rm -f "$work/codex.args"
PLUGINS='linear@claude-plugins-official' PLUGINS_OFF='old@market' cr codex "$repo" "$base" "$work/brief.md"
check "plugin: an already-disabled plugin gets no override" '[ "$(rc)" = 0 ] && ! grep -q "plugins.old@market" "$work/codex.args" && grep -q "plugins_disabled=1" "$work/out"'
rm -f "$work/codex.args"
PLUGINS="$plug" MCP_IGNORE=1 cr codex "$repo" "$base" "$work/brief.md"
check "plugin: refuses when a server stays enabled after the overrides" '[ "$(rc)" = 3 ] && grep -q "still enabled" "$work/err" && [ ! -e "$work/codex.args" ]'
PLUGIN_LIST_FAIL=1 cr codex "$repo" "$base" "$work/brief.md"
check "plugin: refuses when the plugin list can't be read" '[ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ] && [ ! -e "$work/codex.args" ]'
PLUGIN_LIST_GARBAGE=1 cr codex "$repo" "$base" "$work/brief.md"
check "plugin: refuses when the plugin list can't be parsed" '[ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ] && [ ! -e "$work/codex.args" ]'
PLUGINS='foo.bar@market' cr codex "$repo" "$base" "$work/brief.md"
check "plugin: refuses a plugin ID containing a dot" '[ "$(rc)" = 3 ] && grep -q "foo.bar@market" "$work/err" && [ "$(last)" = STATUS=ERROR ] && [ ! -e "$work/codex.args" ]'
PLUGINS='a=b@market' cr codex "$repo" "$base" "$work/brief.md"
check "plugin: refuses a plugin ID containing =" '[ "$(rc)" = 3 ] && grep -q "a=b@market" "$work/err" && [ ! -e "$work/codex.args" ]'
PLUGINS_OFF='foo.bar@market' cr codex "$repo" "$base" "$work/brief.md"
check "plugin: a disabled plugin with an unaddressable ID doesn't block" '[ "$(rc)" = 0 ] && grep -q "plugins_disabled=0" "$work/out"'
# An exit-0 list that is empty or the wrong shape can't prove every plugin and
# server is off, so it refuses too, on the plugin list and on both MCP lists.
refuses() { [ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ] && [ ! -e "$work/codex.args" ]; }
rm -f "$work/codex.args"
rm -f "$work/codex.args"
PLUGIN_LIST_RAW='' cr codex "$repo" "$base" "$work/brief.md"
check "plugin list: empty output with exit 0 refuses" 'refuses'
while IFS='~' read -r label raw; do
  rm -f "$work/codex.args"
  PLUGIN_LIST_RAW="$raw" cr codex "$repo" "$base" "$work/brief.md"
  check "plugin list: $label refuses" 'refuses'
done <<'CASES'
installed is an object~{"installed":{}}
no installed key~{}
top level is an array~[]
entry without pluginId~{"installed":[{"enabled":true}]}
non-string pluginId~{"installed":[{"pluginId":5,"enabled":true}]}
non-boolean enabled~{"installed":[{"pluginId":"x@m","enabled":"true"}]}
CASES
rm -f "$work/codex.args"
MCP_RAW='' cr codex "$repo" "$base" "$work/brief.md"
check "mcp list: empty output with exit 0 refuses" 'refuses'
rm -f "$work/codex.args"
MCP_RAW_FINAL='' cr codex "$repo" "$base" "$work/brief.md"
check "mcp re-list: empty output with exit 0 refuses" 'refuses'
while IFS='~' read -r label raw; do
  rm -f "$work/codex.args"
  MCP_RAW="$raw" cr codex "$repo" "$base" "$work/brief.md"
  check "mcp list: $label refuses" 'refuses'
  rm -f "$work/codex.args"
  MCP_RAW_FINAL="$raw" cr codex "$repo" "$base" "$work/brief.md"
  check "mcp re-list: $label refuses" 'refuses'
done <<'CASES'
a non-array~{}
an entry without name~[{"enabled":false}]
a non-string name~[{"name":5,"enabled":false}]
a non-object entry~["alpha"]
CASES
# A list that holds more than one JSON value can't be trusted (jq -e judges only
# the last), so it refuses on the plugin list and on both MCP lists.
nl=$'\n'
rm -f "$work/codex.args"
PLUGIN_LIST_RAW='{"installed":{}}'"$nl"'{"installed":[]}' cr codex "$repo" "$base" "$work/brief.md"
check "plugin list: two JSON values refuse" 'refuses'
rm -f "$work/codex.args"
PLUGIN_LIST_RAW='{"installed":[]}'"$nl"'{"installed":[]}' cr codex "$repo" "$base" "$work/brief.md"
check "plugin list: two valid JSON values refuse" 'refuses'
rm -f "$work/codex.args"
MCP_RAW='{}'"$nl"'[]' cr codex "$repo" "$base" "$work/brief.md"
check "mcp list: two JSON values refuse" 'refuses'
rm -f "$work/codex.args"
MCP_RAW_FINAL='{}'"$nl"'[]' cr codex "$repo" "$base" "$work/brief.md"
check "mcp re-list: two JSON values refuse" 'refuses'
# An enabled plugin or server with an empty ID or name is never skipped.
rm -f "$work/codex.args"
PLUGIN_LIST_RAW='{"installed":[{"pluginId":"","enabled":true}]}' cr codex "$repo" "$base" "$work/brief.md"
check "plugin list: an enabled plugin with an empty pluginId refuses" 'refuses'
rm -f "$work/codex.args"
MCP_RAW='[{"name":"","enabled":true}]' MCP_RAW_FINAL='[]' cr codex "$repo" "$base" "$work/brief.md"
check "mcp list: a server with an empty name refuses" 'refuses'
rm -f "$work/codex.args"
MCP_RAW_FINAL='[{"name":"","enabled":false}]' cr codex "$repo" "$base" "$work/brief.md"
check "mcp re-list: a server with an empty name refuses" 'refuses'
# Every enabled plugin ID and every server name must match [A-Za-z0-9@_-]+.
for bad in 'has space' $'line\nbreak' 'a/b' 'a"b' "a'b"; do
  rm -f "$work/codex.args"
  PLUGIN_LIST_RAW=$(jq -cn --arg id "$bad@market" '{installed: [{pluginId: $id, enabled: true}]}') cr codex "$repo" "$base" "$work/brief.md"
  check "plugin list: an enabled ID with ${bad//$'\n'/<newline>} refuses" 'refuses'
  rm -f "$work/codex.args"
  MCP_RAW=$(jq -cn --arg n "$bad" '[{name: $n, enabled: true}]') MCP_RAW_FINAL='[]' cr codex "$repo" "$base" "$work/brief.md"
  check "mcp list: a server name with ${bad//$'\n'/<newline>} refuses" 'refuses'
  rm -f "$work/codex.args"
  MCP_RAW_FINAL=$(jq -cn --arg n "$bad" '[{name: $n, enabled: false}]') cr codex "$repo" "$base" "$work/brief.md"
  check "mcp re-list: a server name with ${bad//$'\n'/<newline>} refuses" 'refuses'
done
mkdir -p "$work/home/.codex"
echo 'model = "x"' > "$work/home/.codex/config.toml"
cfg=$(sha256sum "$work/home/.codex/config.toml")
HOME="$work/home" CODEX_HOME="$work/home/.codex" PLUGINS="$plug" cr codex "$repo" "$base" "$work/brief.md"
check "plugin: the user's Codex config is never written" '[ "$(rc)" = 0 ] && [ "$(sha256sum "$work/home/.codex/config.toml")" = "$cfg" ] && [ "$(find "$work/home" -type f | wc -l)" = 1 ]'
PLUGINS="$plug" cr claude "$repo" "$base" "$work/brief.md"
check "plugin: the claude reviewer path is unchanged" '[ "$(rc)" = 0 ] && ! grep -q "plugins\." "$work/claude.args" && ! grep -q plugins_disabled "$work/out"'

cr claude "$repo" "$base" "$work/brief.md"
check "claude: completes" '[ "$(rc)" = 0 ] && [ "$(last)" = STATUS=COMPLETED ]'
check "claude: print mode, read-only tools, no shell, no MCP" 'grep -qx -- "-p" "$work/claude.args" && grep -qx -- "--tools" "$work/claude.args" && grep -qx Read "$work/claude.args" && ! grep -q "Bash" "$work/claude.args" && grep -qx -- "--strict-mcp-config" "$work/claude.args"'
check "claude: reviews a diff written beforehand" 'grep -q "change.diff" "$work/claude.stdin" && grep -q "only the empty state" "$work/claude.stdin"'

STUB_COMMIT="$repo" cr codex "$repo" "$base" "$work/brief.md"
check "a HEAD that moves during review is ERROR" '[ "$(last)" = STATUS=ERROR ] && grep -q "HEAD moved" "$work/err"'
# Fixture commits, the stub's included, never sign and never read the user's
# global or system git config (signing, hooks, identity), so an unattended run
# can't reach a signing agent.
unsigned() { local c n=0; for c in $(git -C "$1" rev-list --all); do n=$((n + 1)); git -C "$1" cat-file commit "$c" | grep -q '^gpgsig' && return 1; done; [ "$n" -gt 0 ]; }
no_user_config() { ! git -C "$1" config --show-scope --list | grep -Eq '^(global|system)[[:space:]]'; }
check "fixture: the stub's commit landed and no fixture commit is signed" '[ "$(git -C "$repo" log -1 --format=%s)" = moved ] && unsigned "$repo"'
check "fixture: git reads no global or system config" 'no_user_config "$repo"'
STUB_TOUCH="$repo/a.txt" cr claude "$repo" "$base" "$work/brief.md"
check "a worktree edited during review is ERROR" '[ "$(last)" = STATUS=ERROR ] && grep -q "worktree changed during review" "$work/err"'
git -C "$repo" checkout -q -- a.txt
rm -f "$work/codex.args"
echo dirty >> "$repo/a.txt"
cr codex "$repo" "$base" "$work/brief.md"
check "an uncommitted edit is refused before review" '[ "$(rc)" = 3 ] && grep -q "uncommitted or untracked" "$work/err" && [ ! -e "$work/codex.args" ]'
git -C "$repo" checkout -q -- a.txt
echo new > "$repo/untracked.txt"
cr claude "$repo" "$base" "$work/brief.md"
check "an untracked file is refused before review" '[ "$(rc)" = 3 ] && grep -q "untracked.txt" "$work/err"'
rm -f "$repo/untracked.txt"

cr gemini "$repo" "$base" "$work/brief.md"
check "unknown reviewer exits 3" '[ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ]'
cr codex "$repo" nope "$work/brief.md"
check "unknown base exits 3" '[ "$(rc)" = 3 ]'
cr codex "$repo" HEAD "$work/brief.md"
check "empty range exits 3" '[ "$(rc)" = 3 ] && grep -q "nothing to review" "$work/err"'
: > "$work/empty.md"
cr codex "$repo" "$base" "$work/empty.md"
check "empty prompt exits 3" '[ "$(rc)" = 3 ]'
cr codex "$repo" "$base"
check "missing argument exits 3" '[ "$(rc)" = 3 ] && grep -q usage "$work/err"'

# Document mode: an uncommitted draft outside any repository.
doc="$work/drafts/viability.md"
mkdir -p "$work/drafts"
printf '%s\n' '# Viability: Example' '**Verdict:** Go' > "$doc"
digest=$(sha256sum "$doc" | cut -d' ' -f1)

cr codex --document "$doc" "$work/brief.md"
check "document codex: completes" '[ "$(rc)" = 0 ] && [ "$(last)" = STATUS=COMPLETED ]'
check "document codex: header names the content digest" 'grep -q "mode=document digest=sha256:$digest" "$work/out"'
check "document codex: codex exec, not codex review" '[ "$(head -n 1 "$work/codex.args")" = exec ] && ! grep -qx review "$work/codex.args"'
check "document codex: same read-only sandbox and MCP lockdown" 'passed "sandbox_mode=\"read-only\"" && passed "approval_policy=\"never\"" && passed "mcp_servers.alpha.enabled=false"'
check "document codex: runs in the snapshot directory, not the draft folder" 'grep -qx -- "--skip-git-repo-check" "$work/codex.args" && [ "$(grep -A1 -x -- -C "$work/codex.args" | tail -n 1)" = "$(cat "$work/codex.pwd")" ] && [ "$(cat "$work/codex.pwd")" != "$work/drafts" ]'
check "document codex: prompt names the digest and carries the brief" 'grep -q "sha256:$digest" "$work/codex.stdin" && grep -q "only the empty state" "$work/codex.stdin"'
check "document: snapshot is removed afterwards" 'snap=$(cat "$work/codex.pwd"); [ ! -e "$snap" ]'

PLUGINS="$plug" cr codex --document "$doc" "$work/brief.md"
check "document codex: plugin-provided servers are disabled by plugin ID" '[ "$(rc)" = 0 ] && passed "plugins.linear@claude-plugins-official.enabled=false" && grep -q "plugins_disabled=2" "$work/out"'
PLUGIN_LIST_FAIL=1 cr codex --document "$doc" "$work/brief.md"
check "document codex: refuses when the plugin list can't be read" '[ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ]'
cr claude --document "$doc" "$work/brief.md"
check "document claude: completes with read-only tools and no MCP" '[ "$(rc)" = 0 ] && grep -qx -- "--tools" "$work/claude.args" && ! grep -q Bash "$work/claude.args" && grep -qx -- "--strict-mcp-config" "$work/claude.args"'
check "document claude: header names the content digest" 'grep -q "mode=document digest=sha256:$digest" "$work/out"'

STUB_TOUCH="$doc" cr claude --document "$doc" "$work/brief.md"
check "document: an edit to the draft mid-review doesn't change the reviewed digest" '[ "$(rc)" = 0 ] && grep -q "digest=sha256:$digest" "$work/out" && [ "$(sha256sum "$doc" | cut -d" " -f1)" != "$digest" ]'
STUB_RC=2 cr codex --document "$doc" "$work/brief.md"
check "document: a failed reviewer is ERROR" '[ "$(rc)" = 2 ] && [ "$(last)" = STATUS=ERROR ]'
cr codex --document "$work/nope.md" "$work/brief.md"
check "document: missing file exits 3" '[ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ]'
cr codex --document "$work/empty.md" "$work/brief.md"
check "document: empty file exits 3" '[ "$(rc)" = 3 ]'
cr codex --document "$doc"
check "document: missing prompt argument exits 3" '[ "$(rc)" = 3 ]'

# Codex connected apps: invisible to `mcp list` and not stopped by the sandbox,
# so `-c features.apps=false` is forced and checked with `features list`.
rm -f "$work/codex.args"
cr codex "$repo" "$base" "$work/brief.md"
check "apps: change mode always passes features.apps=false" '[ "$(rc)" = 0 ] && passed "features.apps=false"'
check "apps: the header reports apps off" 'grep -q "apps=off" "$work/out"'
rm -f "$work/codex.args"
cr codex --document "$doc" "$work/brief.md"
check "apps: document mode always passes features.apps=false" '[ "$(rc)" = 0 ] && passed "features.apps=false" && grep -q "apps=off" "$work/out"'
rm -f "$work/codex.args"
FEATURES_IGNORE=1 cr codex "$repo" "$base" "$work/brief.md"
check "apps: change mode refuses when apps stays on after the override" 'refuses && grep -q "apps" "$work/err"'
FEATURES_IGNORE=1 cr codex --document "$doc" "$work/brief.md"
check "apps: document mode refuses when apps stays on after the override" 'refuses'
FEATURES_FAIL=1 cr codex "$repo" "$base" "$work/brief.md"
check "apps: refuses when features list fails" 'refuses'
FEATURES_RAW='' cr codex "$repo" "$base" "$work/brief.md"
check "apps: refuses when features list prints nothing" 'refuses'
FEATURES_RAW=$'enable_mcp_apps   under development   false\napps_early_resource_discovery   under development   false\nhooks   stable   false\n' cr codex "$repo" "$base" "$work/brief.md"
check "apps: refuses when there is no exact apps row (prefix rows don't count)" 'refuses'
FEATURES_RAW=$'apps   stable   true\nenable_mcp_apps   under development   false\nhooks   stable   false\n' cr codex "$repo" "$base" "$work/brief.md"
check "apps: refuses an apps row that reads true even beside false look-alikes" 'refuses'
FEATURES_RAW=$'apps   stable   maybe\nhooks   stable   false\n' cr codex "$repo" "$base" "$work/brief.md"
check "apps: refuses an apps row whose value isn't false" 'refuses'
rm -f "$work/codex.args"
FEATURES_RAW=$'apps_early_resource_discovery   under development   true\napps   stable   false\nhooks   stable   false\n' cr codex "$repo" "$base" "$work/brief.md"
check "apps: a true look-alike row doesn't block when apps itself is false" '[ "$(rc)" = 0 ] && [ "$(last)" = STATUS=COMPLETED ]'
FEATURES_FAIL=1 cr claude "$repo" "$base" "$work/brief.md"
check "apps: the claude reviewer path is unchanged" '[ "$(rc)" = 0 ] && ! grep -q "features" "$work/claude.args" && ! grep -q "apps=" "$work/out"'

# Hooks are off on every launch. These check the launch arguments against stubs;
# they can't show what an installed CLI does with them.
claude_guarded() { [ "$(grep -A1 -x -- --settings "$work/claude.args" | tail -n 1)" = '{"disableAllHooks":true}' ]; }
codex_guarded() { passed "features.hooks=false" && passed "notify=\[\]"; }
for mode in change document; do
  if [ "$mode" = change ]; then target=("$repo" "$base"); else target=(--document "$doc"); fi
  rm -f "$work/codex.args" "$work/claude.args"
  cr claude "${target[@]}" "$work/brief.md"
  check "hooks: claude $mode launches with all hooks disabled" '[ "$(rc)" = 0 ] && claude_guarded'
  cr codex "${target[@]}" "$work/brief.md"
  check "hooks: codex $mode launches with hooks and notify off" '[ "$(rc)" = 0 ] && codex_guarded'
  rm -f "$work/codex.args"
  HOOKS_IGNORE=1 cr codex "${target[@]}" "$work/brief.md"
  check "hooks: codex $mode refuses when hooks stay on" 'refuses && grep -q "hooks" "$work/err"'
done
rm -f "$work/codex.args"
FEATURES_RAW=$'apps   stable   false\n' cr codex "$repo" "$base" "$work/brief.md"
check "hooks: codex refuses when there is no hooks row" 'refuses'
FEATURES_RAW=$'apps   stable   false\nhooks   stable   false\nhooks   stable   true\n' cr codex "$repo" "$base" "$work/brief.md"
check "hooks: codex refuses two hooks rows that disagree" 'refuses'
FEATURES_RAW=$'apps   stable   false\nhooks   stable   false\nhooks   stable   false\n' cr codex "$repo" "$base" "$work/brief.md"
check "hooks: codex refuses two hooks rows even when both read false" 'refuses'

# Managed policy outranks those switches, so it refuses the launch.
managed="$work/managed"
export CROSS_REVIEW_EXTRA_MANAGED_DIR="$managed"
claude_refuses() { [ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ] && [ ! -e "$work/claude.args" ]; }
for case in 'managed-settings.json~{"hooks":{}}' 'managed-settings.json~{"enabledPlugins":{"a@b":true}}' \
  'managed-settings.json~not json' 'managed-settings.d/10-x.json~{"hooks":{}}'; do
  rm -rf "$managed" "$work/claude.args"; mkdir -p "$managed/managed-settings.d"
  printf '%s' "${case#*~}" > "$managed/${case%%~*}"
  cr claude "$repo" "$base" "$work/brief.md"
  check "managed: claude refuses ${case%%~*} holding ${case#*~}" 'claude_refuses'
done
rm -rf "$managed" "$work/claude.args"; mkdir -p "$managed"; mkfifo "$managed/managed-settings.json"
CROSS_REVIEW_EXTRA_MANAGED_DIR="$managed" PATH="$stubs:$PATH" timeout 10 bash "$here/cross-review.sh" claude "$repo" "$base" "$work/brief.md" > "$work/out" 2> "$work/err"; echo $? > "$work/fifo.rc"
check "managed: claude refuses settings that are a pipe instead of waiting" '[ "$(cat "$work/fifo.rc")" = 3 ] && [ ! -e "$work/claude.args" ]'
rm -rf "$managed"; mkdir -p "$managed"; echo '{"model":"x"}' > "$managed/managed-settings.json"
cr claude "$repo" "$base" "$work/brief.md"
check "managed: claude runs under a policy without hooks or plugins" '[ "$(rc)" = 0 ]'
rm -rf "$managed" "$work/claude.args"; mkdir -p "$work/cfg"; echo '{"hooks":{}}' > "$work/cfg/remote-settings.json"
CLAUDE_CONFIG_DIR="$work/cfg" cr claude "$repo" "$base" "$work/brief.md"
check "managed: claude refuses cached server-managed hooks" 'claude_refuses'
for name in requirements.toml managed_config.toml; do
  rm -rf "$managed" "$work/codex.args"; mkdir -p "$managed"; echo '[hooks]' > "$managed/$name"
  cr codex "$repo" "$base" "$work/brief.md"
  check "managed: codex refuses $name with hooks" 'refuses'
done
# An escaped key is still the key, and a policy that can't be parsed is unknown.
for text in '"n\u006ftify" = ["x"]' '[features]
"h\u006foks" = true' 'not toml'; do
  rm -rf "$managed" "$work/codex.args"; mkdir -p "$managed"; printf '%s\n' "$text" > "$managed/requirements.toml"
  cr codex "$repo" "$base" "$work/brief.md"
  check "managed: codex refuses a policy holding ${text//$'\n'/ }" 'refuses'
done
rm -rf "$managed"; mkdir -p "$managed"; printf '# no hooks here\nmodel = "x"\n' > "$managed/requirements.toml"
cr codex "$repo" "$base" "$work/brief.md"
check "managed: codex runs under a policy without hooks or notify" '[ "$(rc)" = 0 ]'
# An inherited noglob must not hide the drop-in files.
rm -rf "$managed"; mkdir -p "$managed/managed-settings.d"; echo '{"hooks":{}}' > "$managed/managed-settings.d/10-x.json"
rm -f "$work/claude.args"
env SHELLOPTS=noglob PATH="$stubs:$PATH" bash "$here/cross-review.sh" claude "$repo" "$base" "$work/brief.md" > "$work/out" 2> "$work/err"; echo $? > "$work/rc"
check "managed: claude refuses drop-in hooks under inherited noglob" 'claude_refuses'
# A policy directory that can't be searched hides its files; it isn't empty.
if [ "$(id -u)" != 0 ]; then
  rm -rf "$managed"; mkdir -p "$managed"; echo '{"hooks":{}}' > "$managed/managed-settings.json"; echo '[hooks]' > "$managed/requirements.toml"
  chmod 000 "$managed"
  rm -f "$work/claude.args" "$work/codex.args"
  cr claude "$repo" "$base" "$work/brief.md"
  check "managed: claude refuses a policy directory it can't search" 'claude_refuses'
  cr codex "$repo" "$base" "$work/brief.md"
  check "managed: codex refuses a policy directory it can't search" 'refuses'
  chmod 700 "$managed"
fi
rm -rf "$managed"
cr claude "$repo" "$base" "$work/brief.md"
check "managed: claude runs when the policy directory doesn't exist" '[ "$(rc)" = 0 ]'
cr codex "$repo" "$base" "$work/brief.md"
check "managed: codex runs when the policy directory doesn't exist" '[ "$(rc)" = 0 ]'
unset CROSS_REVIEW_EXTRA_MANAGED_DIR

# A final status check that fails prints nothing; it must not read as clean.
# The wrapper fails `git status` only once the reviewer has run.
mkdir -p "$work/gitwrap"
cat > "$work/gitwrap/git" <<'EOF'
#!/usr/bin/env bash
reviewed=""
{ [ -e "$STUB_WORK/codex.args" ] || [ -e "$STUB_WORK/claude.args" ]; } && reviewed=1
if [ -n "${HEAD_FAIL:-}" ] && [ -n "$reviewed" ] && [ "$*" = "rev-parse HEAD" ]; then
  "$REAL_GIT" "$@"; exit 128
fi
if [ -n "${SUBHEAD_FAIL:-}" ] && [ -n "$reviewed" ] && [[ "$*" = "-C ./"*" rev-parse -q --verify HEAD^{commit}" ]]; then
  "$REAL_GIT" "$@"; exit 128
fi
if [ -n "${PROBE_SUBHEAD_FAIL:-}" ]; then
  [[ " $* " != *" core.fileMode=true "*" status "* ]] || : > "$STUB_WORK/probing"
  # Fail that check's read only: later ones work, so a dropped check goes unnoticed.
  if [ -e "$STUB_WORK/probing" ] && [ ! -e "$STUB_WORK/probe-read-failed" ] && [[ "$*" = "-C ./"*" rev-parse -q --verify HEAD^{commit}" ]]; then
    : > "$STUB_WORK/probe-read-failed"; "$REAL_GIT" "$@"; exit "$PROBE_SUBHEAD_FAIL"
  fi
fi
if [ -n "${LINKS_FAIL:-}" ] && [ -n "$reviewed" ] && [ "$*" = "ls-files -s -z" ]; then exit 128; fi
if [ -n "${PROBE_FAIL:-}" ] && [[ " $* " = *" ls-files -o "* ]] && [ ! -e "$STUB_WORK/probe-failed" ]; then
  : > "$STUB_WORK/probe-failed"; exit 128
fi
if [ -n "${STRICT_FAIL:-}" ] && [[ " $* " = *" core.fileMode=true "*" status "* ]] && [ ! -e "$STUB_WORK/strict-failed" ]; then
  : > "$STUB_WORK/strict-failed"; exit 128
fi
if [[ " $* " = *" status "* ]] && [ -n "${STATUS_BLANK:-}" ]; then exit 0; fi
if [[ " $* " = *" status "* ]]; then
  echo status >> "$STUB_WORK/status.calls"
  if [ -n "${STATUS_FAIL:-}" ] && [ -n "$reviewed" ]; then
    echo "fatal: injected status failure" >&2; exit 128
  fi
fi
exec "$REAL_GIT" "$@"
EOF
chmod +x "$work/gitwrap/git"
REAL_GIT=$(command -v git); export REAL_GIT
for reviewer in codex claude; do
  rm -f "$work/codex.args" "$work/claude.args" "$work/status.calls"
  PATH="$work/gitwrap:$PATH" cr "$reviewer" "$repo" "$base" "$work/brief.md"
  check "status: $reviewer clean review runs every status check and completes" '[ "$(rc)" = 0 ] && [ "$(last)" = STATUS=COMPLETED ] && [ "$(wc -l < "$work/status.calls")" = 5 ]'
  rm -f "$work/codex.args" "$work/claude.args"
  STATUS_FAIL=1 PATH="$work/gitwrap:$PATH" cr "$reviewer" "$repo" "$base" "$work/brief.md"
  rm -f "$work/codex.args" "$work/claude.args"
  HEAD_FAIL=1 PATH="$work/gitwrap:$PATH" cr "$reviewer" "$repo" "$base" "$work/brief.md"
  head_fail="$(rc) $(last)"
  rm -f "$work/codex.args" "$work/claude.args"
  STATUS_FAIL=1 PATH="$work/gitwrap:$PATH" cr "$reviewer" "$repo" "$base" "$work/brief.md"
  check "status: $reviewer final HEAD read that prints the SHA but fails is ERROR" '[ "$head_fail" = "1 STATUS=ERROR" ]'
  check "status: $reviewer failed final status is ERROR" '[ "$(rc)" = 1 ] && [ "$(last)" = STATUS=ERROR ] && grep -q "final check: git status failed" "$work/err"'
done
rm -f "$work/codex.args" "$work/claude.args"
STRICT_FAIL=1 PATH="$work/gitwrap:$PATH" cr claude "$repo" "$base" "$work/brief.md"
check "status: a strict check that can't run refuses the review instead of being dropped" '[ -e "$work/strict-failed" ] && [ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ]'
LINKS_FAIL=1 PATH="$work/gitwrap:$PATH" cr claude "$repo" "$base" "$work/brief.md"
check "status: a failed final submodule listing is ERROR" '[ "$(rc)" = 1 ] && [ "$(last)" = STATUS=ERROR ] && grep -q "cannot list submodules" "$work/err"'
STUB_TOUCH="$repo/new.txt" cr claude "$repo" "$base" "$work/brief.md"
check "status: an untracked file left by the reviewer is ERROR" '[ "$(rc)" = 1 ] && [ "$(last)" = STATUS=ERROR ] && grep -q "worktree changed" "$work/err"'
rm -f "$repo/new.txt"

# Changes git status can skip. Each stub reviewer makes one while "reviewing".
mkdir -p "$work/mutbin"
cat > "$work/mutbin/claude" <<'EOF'
#!/usr/bin/env bash
cat > /dev/null
eval "$MUTATE"
echo "$MUTATE" > "$STUB_WORK/mutated"
EOF
chmod +x "$work/mutbin/claude"
errors_after() { # <label> <repo> <base> <mutation>
  MUTATE=: stubs="$work/mutbin" cr claude "$2" "$3" "$work/brief.md"
  check "hidden: $1, control completes" '[ "$(rc)" = 0 ]'
  MUTATE=$4 stubs="$work/mutbin" cr claude "$2" "$3" "$work/brief.md"
  check "hidden: $1 is ERROR" '[ "$(cat "$work/mutated")" != : ] && [ "$(rc)" = 1 ] && [ "$(last)" = STATUS=ERROR ]'
}
if [ "$(id -u)" != 0 ]; then
  errors_after "an untracked file in an unreadable directory" "$repo" "$base" 'mkdir private; echo x > private/new.txt; chmod 300 private'
  chmod 700 "$repo/private"; rm -rf "$repo/private"
fi
errors_after "an edit marked assume-unchanged" "$repo" "$base" 'git update-index --assume-unchanged b.txt; echo x >> b.txt'
git -C "$repo" update-index --no-assume-unchanged b.txt; git -C "$repo" checkout -q b.txt
# Settings that make git trust something other than the file itself.
git -C "$repo" config status.showUntrackedFiles no
errors_after "an untracked file with showUntrackedFiles = no" "$repo" "$base" 'echo x > new.txt'
rm -f "$repo/new.txt"; git -C "$repo" config --unset status.showUntrackedFiles
# A same-size rewrite that keeps the old modification time. Git compares change
# times in whole seconds, so the stub waits for the next one.
for setting in core.trustctime=false core.checkStat=minimal; do
  touch -d '2001-01-01 00:00:00' "$repo/b.txt"; git -C "$repo" status --porcelain > /dev/null
  git -C "$repo" config "${setting%=*}" "${setting#*=}"
  errors_after "a same-size edit under $setting" "$repo" "$base" 'sleep 1.1; tr "a-z" "b-za" < b.txt > "$STUB_WORK/swap"; cat "$STUB_WORK/swap" > b.txt; touch -d "2001-01-01 00:00:00" b.txt'
  git -C "$repo" config --unset "${setting%=*}"; git -C "$repo" checkout -q -f b.txt
done
git -C "$repo" config core.fileMode false
errors_after "an executable bit with core.fileMode = false" "$repo" "$base" 'chmod +x b.txt'
chmod -x "$repo/b.txt"
# Where the checkout needs the setting, as on a drive without mode bits, a review still runs.
chmod +x "$repo/b.txt"
cr claude "$repo" "$base" "$work/brief.md"
check "a checkout that is only clean with core.fileMode = false is still reviewed" '[ "$(rc)" = 0 ]'
chmod -x "$repo/b.txt"; git -C "$repo" config core.fileMode true
if [ ! -e "$repo/B.TXT" ]; then
  git -C "$repo" config core.ignoreCase true
  errors_after "a file differing only in case with core.ignoreCase = true" "$repo" "$base" 'echo x > B.txt'
  rm -f "$repo/B.txt"
  # What is ignored still follows the setting: the last matching pattern wins, in any case.
  printf '%s\n' '*.log' '!important.log' 'build/' > "$repo/.git/info/exclude"
  errors_after "a file un-ignored only with core.ignoreCase = true" "$repo" "$base" 'echo x > Important.log'
  rm -f "$repo/Important.log"
  MUTATE='mkdir Build; echo x > Build/cache' stubs="$work/mutbin" cr claude "$repo" "$base" "$work/brief.md"
  check "a file ignored only with core.ignoreCase = true is still ignored" '[ -e "$repo/Build/cache" ] && [ "$(rc)" = 0 ]'
  # A git failure during the case check is an error, never a skipped check.
  PROBE_FAIL=1 PATH="$work/gitwrap:$PATH" cr claude "$repo" "$base" "$work/brief.md"
  check "case: a failed listing refuses the review instead of skipping the check" '[ -e "$work/probe-failed" ] && [ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ]'
  rm -rf "$repo/Build"
  echo x > "$repo/important.log"; git -C "$repo" add -f important.log; git -C "$repo" commit -q -m log
  errors_after "a case variant of a tracked file, un-ignored only with core.ignoreCase = true" "$repo" "$base" 'echo x > Important.log'
  rm -f "$repo/Important.log"
  # Ignored files with names git reads as patterns, and the caller's pathspec settings, change nothing.
  printf '%s\n' ':memory:' '\[id\].log' >> "$repo/.git/info/exclude"; : > "$repo/:memory:"; : > "$repo/[id].log"
  errors_after "a case variant beside ignored files with special names" "$repo" "$base" 'echo x > B.txt'
  rm -f "$repo/B.txt"
  GIT_LITERAL_PATHSPECS=1 cr claude "$repo" "$base" "$work/brief.md"
  check "case: a caller's pathspec settings don't stop a clean review" '[ "$(rc)" = 0 ]'
  rm -f "$repo/:memory:" "$repo/[id].log"
  # A variant that is there from the start is a second file: refuse, don't stop looking.
  echo x > "$repo/B.txt"
  cr claude "$repo" "$base" "$work/brief.md"
  check "case: a case variant present before the review refuses it" '[ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ] && grep -q "only in case" "$work/err"'
  rm -f "$repo/B.txt"
  # On a case-insensitive filesystem (.GIT is .git) the checkout may need the setting, so the review runs.
  echo .GIT >> "$repo/.git/info/exclude"; : > "$repo/.GIT"; echo x > "$repo/B.txt"
  cr claude "$repo" "$base" "$work/brief.md"
  check "case: a separate file named .GIT doesn't turn the check off" '[ "$(rc)" = 3 ] && grep -q "only in case" "$work/err"'
  ln -sf .git "$repo/.GIT"
  cr claude "$repo" "$base" "$work/brief.md"
  check "case: a checkout that needs core.ignoreCase = true is still reviewed" '[ "$(rc)" = 0 ]'
  rm -f "$repo/.GIT" "$repo/B.txt"
  mkdir "$repo/src"; echo t > "$repo/src/lib"; git -C "$repo" add src; git -C "$repo" commit -q -m src; echo SRC/ >> "$repo/.git/info/exclude"
  errors_after "a repository in a case variant of a tracked directory" "$repo" "$base" 'git init -q SRC; echo x > SRC/lib'
  rm -rf "$repo/SRC"; git init -q "$repo/SRC"; mkdir "$repo/SRC/lib"; echo x > "$repo/SRC/lib/other"; echo x > "$repo/SRC/other"
  cr claude "$repo" "$base" "$work/brief.md"
  check "case: an ignored repository whose files match no tracked name is left alone" '[ "$(rc)" = 0 ]'
  rm -rf "$repo/SRC"
  if [ "$(id -u)" != 0 ]; then
    errors_after "an ignored case variant directory that can't be read" "$repo" "$base" 'mkdir SRC; echo x > SRC/lib; chmod 300 SRC'
    chmod 700 "$repo/SRC"; rm -rf "$repo/SRC"
  fi
  # More matches than a pipe holds.
  mkdir "$repo/many"; (cd "$repo/many" && for i in $(seq 2500); do : > "a_file_with_a_rather_long_name_$i"; done)
  git -C "$repo" add many; git -C "$repo" commit -q -m many
  errors_after "thousands of case variants" "$repo" "$base" 'cp -r many Many'
  rm -rf "$repo/Many"; git -C "$repo" rm -rq src many; git -C "$repo" commit -q -m "no src, no many"
  git -C "$repo" rm -q important.log; git -C "$repo" commit -q -m "no log"
  : > "$repo/.git/info/exclude"; git -C "$repo" config --unset core.ignoreCase
fi
git clone -q "$repo" "$work/linked"; ln -s b.txt "$work/linked/link"
git -C "$work/linked" add link; git -C "$work/linked" commit -q -m link; git -C "$work/linked" config core.symlinks false
errors_after "a symlink turned into a file with core.symlinks = false" "$work/linked" "$base" 'rm link; git restore -- link; [ ! -L link ]'
# A file watcher that always answers "nothing changed".
printf '%s\n' '#!/bin/sh' "printf 'token\\0'" > "$work/watcher"; chmod +x "$work/watcher"
git -C "$repo" config core.fsmonitorHookVersion 2; git -C "$repo" config core.fsmonitor "$work/watcher"
git -C "$repo" update-index --fsmonitor; git -C "$repo" status --porcelain > /dev/null
MUTATE='git update-index --fsmonitor; git status --porcelain >/dev/null; echo x >> b.txt; [ -z "$(git status --porcelain)" ] && touch "$STUB_WORK/watcher-hid-it"' stubs="$work/mutbin" cr claude "$repo" "$base" "$work/brief.md"
check "hidden: an edit a file watcher doesn't report is ERROR" '[ -e "$work/watcher-hid-it" ] && [ "$(rc)" = 1 ] && [ "$(last)" = STATUS=ERROR ]'
git -C "$repo" config --unset core.fsmonitor; git -C "$repo" config --unset core.fsmonitorHookVersion
git -C "$repo" update-index --no-fsmonitor; git -C "$repo" checkout -q -f b.txt
git init -q -b main "$work/inner"; echo in > "$work/inner/f"; git -C "$work/inner" add f; git -C "$work/inner" commit -q -m inner
git clone -q "$repo" "$work/super"
git -C "$work/super" -c protocol.file.allow=always submodule --quiet add "$work/inner" sub
git -C "$work/super" config -f .gitmodules submodule.sub.ignore all
git -C "$work/super" add .gitmodules; git -C "$work/super" commit -q -m sub
errors_after "an edit inside a submodule with ignore = all" "$work/super" "$base" 'echo x >> sub/f'
git -C "$work/super/sub" checkout -q f
if [ ! -e "$work/super/SUB" ]; then
  git -C "$work/super" config core.ignoreCase true; echo SUB/ > "$work/super/.git/info/exclude"
  errors_after "a repository in a case variant of a submodule" "$work/super" "$base" 'git init -q SUB'
  rm -rf "$work/super/SUB"
  errors_after "a bare repository in a case variant of a submodule" "$work/super" "$base" 'git clone -q --bare sub SUB'
  rm -rf "$work/super/SUB"
  errors_after "a repository below a case variant of a submodule" "$work/super" "$base" 'git clone -q sub SUB/deeper'
  rm -rf "$work/super/SUB"; : > "$work/super/.git/info/exclude"
  errors_after "a plain directory in a case variant of a submodule" "$work/super" "$base" 'mkdir SUB; echo x > SUB/file; [ -z "$(git status --porcelain)" ]'
  rm -rf "$work/super/SUB"
  git clone -q "$work/super" "$work/deep"; git -C "$work/deep" -c protocol.file.allow=always submodule --quiet add "$work/inner" vendor/core
  git -C "$work/deep" commit -q -m deep; git -C "$work/deep" config core.ignoreCase true; echo Vendor/ > "$work/deep/.git/info/exclude"
  git init -q "$work/deep/Vendor"
  errors_after "a submodule's case variant inside another repository" "$work/deep" "$base" 'git init -q Vendor/core'
  : > "$work/super/.git/info/exclude"; git -C "$work/super" config --unset core.ignoreCase
fi
sub_head=$(git -C "$work/super/sub" rev-parse HEAD)
rm -f "$work/codex.args" "$work/claude.args"
SUBHEAD_FAIL=1 PATH="$work/gitwrap:$PATH" cr claude "$work/super" "$base" "$work/brief.md"
check "submodule: a final HEAD read that prints the commit but fails is ERROR" '[ "$(rc)" = 1 ] && [ "$(last)" = STATUS=ERROR ]'
# Exit 1 is what git gives for a branch it can't read, as for one with no commit.
for code in 128 1; do
  rm -f "$work/probing" "$work/probe-read-failed"
  PROBE_SUBHEAD_FAIL=$code PATH="$work/gitwrap:$PATH" cr claude "$work/super" "$base" "$work/brief.md"
  check "submodule: a HEAD read that exits $code during a strict check refuses instead of dropping the check" '[ -e "$work/probe-read-failed" ] && [ "$(rc)" = 3 ] && [ "$(last)" = STATUS=ERROR ]'
done
errors_after "an ignored submodule replaced by a link to the same commit elsewhere" "$work/super" "$base" 'git clone -q sub "$STUB_WORK/twin"; mv sub "$STUB_WORK/sub.kept"; ln -s "$STUB_WORK/twin" sub'
rm "$work/super/sub"; mv "$work/sub.kept" "$work/super/sub"
errors_after "a submodule entry marked assume-unchanged" "$work/super" "$base" 'git update-index --assume-unchanged sub'
git -C "$work/super" update-index --no-assume-unchanged sub
errors_after "a submodule switched to a branch with no commit" "$work/super" "$base" 'git -C sub switch -q --orphan scratch'
git -C "$work/super/sub" checkout -q "$sub_head"
errors_after "a new commit in a submodule with ignore = all" "$work/super" "$base" 'git -C sub commit -q --allow-empty -m moved'
git -C "$work/super/sub" checkout -q "$sub_head"
errors_after "a new commit behind a flagged submodule entry" "$work/super" "$base" 'git update-index --assume-unchanged sub; git -C sub commit -q --allow-empty -m moved'
git -C "$work/super" update-index --no-assume-unchanged sub; git -C "$work/super/sub" checkout -q "$sub_head"
errors_after "an edit marked skip-worktree" "$repo" "$base" 'git update-index --skip-worktree b.txt; echo x >> b.txt'
git -C "$repo" update-index --no-skip-worktree b.txt; git -C "$repo" checkout -q b.txt
mkdir "$repo/dir"; echo d > "$repo/dir/d.txt"; git -C "$repo" add dir; git -C "$repo" commit -q -m dir
errors_after "a flagged edit outside the subdirectory the review was given" "$repo/dir" "$base" 'git update-index --assume-unchanged ../b.txt; echo x >> ../b.txt'
git -C "$repo" update-index --no-assume-unchanged b.txt; git -C "$repo" checkout -q b.txt
# A relative path means the one here, not one CDPATH finds elsewhere.
mkdir "$work/elsewhere"; git clone -q "$repo" "$work/elsewhere/repo"; echo dirty > "$repo/dirty.txt"
(cd "$work" && CDPATH="$work/elsewhere" cr claude repo "$base" "$work/brief.md")
check "a caller's CDPATH doesn't redirect a relative worktree path" '[ "$(rc)" = 3 ] && grep -q "dirty.txt" "$work/err"'
rm -f "$repo/dirty.txt"
# A branch that only moves an ignored submodule still has something to review.
git clone -q "$work/super" "$work/moved"
git -C "$work/moved" -c protocol.file.allow=always submodule --quiet update --init
git -C "$work/moved/sub" commit -q --allow-empty -m moved
git -C "$work/moved" add -f sub; git -C "$work/moved" -c diff.ignoreSubmodules=none commit -q -m "move sub"
git -C "$work/moved" config submodule.sub.ignore all
cr claude "$work/moved" HEAD~1 "$work/brief.md"
check "submodule: a branch that only moves an ignored submodule is reviewed" '[ "$(rc)" = 0 ]'
# A document review names the snapshot's digest, so the snapshot must not change.
for code in 0 17; do
  MUTATE='for d; do [ ! -f "$d/$SNAP" ] || echo x >> "$d/$SNAP"; done; exit '"$code" SNAP=$(basename "$doc") stubs="$work/mutbin" cr claude --document "$doc" "$work/brief.md"
  check "document: a snapshot changed by a reviewer exiting $code is ERROR" '[ "$(rc)" = $((code ? code : 1)) ] && [ "$(last)" = STATUS=ERROR ] && grep -q "snapshot changed" "$work/err"'
done
# What Claude was actually handed: the diff file in the directory it may read.
seen_diff() { # <worktree> <base>
  rm -f "$work/seen.diff"
  MUTATE='for d; do [ ! -f "$d/change.diff" ] || cp "$d/change.diff" "$STUB_WORK/seen.diff"; done' stubs="$work/mutbin" cr claude "$1" "$2" "$work/brief.md"
}
seen_diff "$work/moved" HEAD~1
check "submodule: Claude's diff shows the ignored submodule's move" '[ "$(rc)" = 0 ] && grep -q "^+Subproject commit" "$work/seen.diff"'
git init -q -b main "$work/wide"; mkdir "$work/wide/in"; echo 1 > "$work/wide/in/a"; echo 1 > "$work/wide/out"
git -C "$work/wide" add .; git -C "$work/wide" commit -q -m one
echo 2 > "$work/wide/in/a"; echo 2 > "$work/wide/out"; git -C "$work/wide" commit -q -am both
echo 3 > "$work/wide/out"; git -C "$work/wide" commit -q -am outside
git -C "$work/wide" config diff.relative true; git -C "$work/wide" config diff.external true
echo "out diff=blank" > "$work/wide/.git/info/attributes"; git -C "$work/wide" config diff.blank.textconv true
seen_diff "$work/wide/in" HEAD~2
check "range: diff.relative and diff.external or a textconv filter don't shorten Claude's diff" '[ "$(rc)" = 0 ] && grep -qx "+3" "$work/seen.diff" && grep -q "b/in/a" "$work/seen.diff" && grep -q "b/out" "$work/seen.diff"'
seen_diff "$work/wide/in" HEAD~1
check "range: a branch that only changes files outside the given subdirectory is reviewed" '[ "$(rc)" = 0 ]'
MUTATE='echo x > "'"$work"'/wide/stray"; exit 2' stubs="$work/mutbin" cr claude "$work/wide" HEAD~1 "$work/brief.md"
check "a failed reviewer's exit status survives a failed final check" '[ "$(rc)" = 2 ] && [ "$(last)" = STATUS=ERROR ] && grep -q "worktree changed" "$work/err"'
rm -f "$work/wide/stray"
git clone -q "$work/super" "$work/bare-sub"
errors_after "a file in a submodule that isn't checked out" "$work/bare-sub" "$base" 'echo x > sub/new.txt'
rm -f "$work/bare-sub/sub/new.txt"
errors_after "a file beside an empty .git in a submodule that isn't checked out" "$work/bare-sub" "$base" 'mkdir sub/.git; echo x > sub/new.txt'
# Even if git's status missed it, that folder must not be checked as its parent, over and over.
STATUS_BLANK=1 PATH="$stubs:$work/gitwrap:$PATH" timeout 20 bash "$here/cross-review.sh" claude "$work/bare-sub" "$base" "$work/brief.md" > "$work/out" 2> "$work/err"
echo $? > "$work/rc"
check "submodule: a folder with an empty .git is refused at once" '[ "$(rc)" = 3 ] && grep -q "not the root of a git checkout" "$work/err"'
if [ "$(id -u)" != 0 ]; then
  errors_after "an edit in a submodule made unreadable" "$work/super" "$base" 'echo x >> sub/f; chmod 000 sub'
  chmod 755 "$work/super/sub"; git -C "$work/super/sub" checkout -q f
fi
git clone -q "$repo" "$work/named"
git -C "$work/named" -c protocol.file.allow=always submodule --quiet add "$work/inner" "lib café"
git -C "$work/named" commit -q -m named
errors_after "a flagged edit in a submodule with a space and an accent" "$work/named" "$base" 'git config "submodule.lib café.active" false; git -C "lib café" update-index --assume-unchanged f; echo x >> "lib café/f"'
errors_after "a flagged edit in an inactive submodule" "$work/super" "$base" 'git config submodule.sub.active false; git -C sub update-index --assume-unchanged f; echo x >> sub/f'
GIT_DIR="$work/inner/.git" GIT_WORK_TREE="$work/inner" cr claude "$repo" "$base" "$work/brief.md"
check "a caller's GIT_DIR doesn't redirect the review" '[ "$(rc)" = 0 ] && grep -q "head=$(git -C "$repo" rev-parse HEAD)" "$work/out"'
git -C "$repo" update-index --assume-unchanged b.txt
cr claude "$repo" "$base" "$work/brief.md"
check "hidden: a file already marked assume-unchanged refuses the review" '[ "$(rc)" = 3 ] && grep -q "assume-unchanged" "$work/err"'
git -C "$repo" update-index --no-assume-unchanged b.txt

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
