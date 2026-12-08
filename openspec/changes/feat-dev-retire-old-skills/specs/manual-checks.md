# Manual checks: retire the old workflow skills

Run each block with `bash` from the worktree root. `BASE=7698114`. Set `TMPDIR` to a scratch directory first. "Today" is the result on the tree before implementation.

## Story 1: only the kept skills remain

### M1. The six folders are gone (AC 1.1)
```bash
for n in team learn discovery spec-writer arch-review cross-review; do [ -e skills/$n ] && echo "still there: skills/$n"; done
```
Expected: no output. **Today FAILS:** six `still there:` lines.

### M2. The kept skills validate (AC 1.2, control)
```bash
for n in dev github linear verify-change product-research; do agentskills validate skills/$n; done
```
Expected: five `Valid skill:` lines. Today passes.

### M3. Install removes the six dangling links (AC 1.3)
Replays in a throwaway repository with `HOME` inside it and an explicit target. Never touches installed links.
```bash
BASE=7698114; S=$(mktemp -d); R="$S/catalog"; mkdir -p "$R" "$S/home"
export HOME="$S/home" XDG_CONFIG_HOME="$S/home/.config" GIT_CONFIG_NOSYSTEM=1
git archive $BASE scripts skills | tar -x -C "$R"
git -C "$R" init -q && git -C "$R" add -A &&
  git -C "$R" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -qm base
bash "$R/scripts/install.sh" "$S/target"
rm -rf "$R/skills" "$R/scripts"; cp -a skills scripts "$R/"
bash "$R/scripts/install.sh" "$S/target"
echo "links: $(ls "$S/target" | tr '\n' ' ')"; rm -rf "$S"
```
Expected: `linked 11 skills`, then `removed stale` for `arch-review`, `cross-review`, `discovery`, `learn`, `spec-writer`, `team`, then `linked 5 skills` and `links: dev github linear product-research verify-change`.
**Today FAILS:** `linked 11 skills` twice, no `removed stale`, all 11 links listed.

## Story 2: nothing is lost

### M4. Every deleted file has a counterpart (AC 2.1, 2.2, 2.3; control)
```bash
BASE=7698114
map() { case $1 in
  team/SKILL.md) echo references/playbook-team.md;;
  team/references/*) echo references/team-${1##*/};;
  learn/SKILL.md) echo references/playbook-learn.md;;
  learn/references/inbox.md) echo references/learn-inbox.md;;
  discovery/SKILL.md) echo references/playbook-discovery.md;;
  spec-writer/SKILL.md) echo references/spec-writer.md;;
  arch-review/SKILL.md) echo references/arch-review.md;;
  cross-review/SKILL.md) echo references/cross-review.md;;
  cross-review/references/*) echo references/cross-review-${1##*/};;
  cross-review/scripts/*) echo scripts/${1##*/};;
  */LICENSE.txt) echo LICENSE.txt;;
  *) echo UNMAPPED;; esac; }
git ls-tree -r --name-only $BASE -- skills/{team,learn,discovery,spec-writer,arch-review,cross-review} |
while read -r f; do d=skills/dev/$(map "${f#skills/}")
  [ -f "$d" ] || { echo "MISSING $f -> $d"; continue; }
  git show $BASE:"$f" | cmp -s - "$d" && echo "same $f" || echo "differs $f -> $d"
done
for f in cross-review.sh test-cross-review.sh; do [ -x skills/dev/scripts/$f ] || echo "NOT EXECUTABLE $f"; done
for n in team learn; do u=$(git show $BASE:skills/$n/SKILL.md | sed -nE 's/^ *upstream: "(.*)"/\1/p')
  grep -qF "$u" skills/dev/SKILL.md || echo "PIN MISSING $n"; done
git diff --stat $BASE -- skills/dev/scripts skills/github/scripts scripts .github .coderabbit.yaml
```
Expected: no `MISSING`, `UNMAPPED`, `NOT EXECUTABLE` or `PIN MISSING`; empty diff stat; `same` for both scripts, both licenses, `team/references/run-state.md`, `cross-review/references/review-continuity.md` and `coderabbit.md`. Today passes.

Paper replay (AC 2.1): for each `differs` pair, `diff <(git show 7698114:<old>) <new>` shows only what `retirement-evidence.md` lists for that row.

## Story 3: every pointer names something that exists

### M5. No live mention treats a retired name as a skill (AC 3.1, 3.3)
Searches tracked files outside `openspec/` and the six folders (M1 covers those). Deliberately not matched: `<common git dir>/team/`, `TEAM:` lines, `/dev <playbook>`, `` `<name>` playbook ``, `dev` reference and script filenames, "cross-review" as the activity, upstream URLs, Linear's `team` field, `dev`'s quoted `"use dev to ..."` examples, and the phrase ``retired `team` skill``.
```bash
N='(team|learn|discovery|spec-writer|arch-review|cross-review)'
live() {
  git grep -nI -e '' -- . ':!openspec' ':!skills/team' ':!skills/learn' ':!skills/discovery' \
    ':!skills/spec-writer' ':!skills/arch-review' ':!skills/cross-review' |
    sed -E 's#https?://[^ )"]+##g; s#retired `team` skill##g; s#"use dev to [^"]*"##g'
}
echo "--- command"; live | grep -E "(^|[^A-Za-z0-9_.>/-])/$N(\$|[^A-Za-z0-9_./-]|\.(\$|[^A-Za-z0-9]))" | cut -c1-120
echo "--- path";    live | grep -E "(\.\./|skills/)$N(\$|[^A-Za-z0-9_.-])" | cut -c1-120
echo "--- skill";   live | grep -E "(^|[^A-Za-z0-9_-])\`?$N\`? skills?([^A-Za-z0-9_-]|\$)" | cut -c1-120
echo "--- verb";    live | grep -E "(^|[^A-Za-z-])([Uu]se|[Ii]nvoke|[Cc]all|[Ll]oad|[Rr]un|[Ss]tart)s? (the )?\`?$N\`?(\$|[^A-Za-z0-9_\`.-]|\.\$)" | cut -c1-120
echo "--- bare (outside skills/dev)"
live | grep -vE '^skills/dev/|^skills/linear/references/openspec-issues\.md:[0-9]+:- `team`:' |
  sed -E "s#\`$N\` playbook##g" | grep -E "\`$N( [^\`]*)?\`|(^|[^A-Za-z-])dev (and|or) team([^A-Za-z-]|\$)" | cut -c1-120
echo "--- overlap"
live | grep -E '[Dd]uring the overlap|[Ee]ither (entry|copy|runner)|[Bb]oth (entries|copies|runners)|`team` entry|which entry|the skill (or|and) the playbook|\(the skill or the playbook\)|like the `team` skill' | cut -c1-120
```
Expected: the six headings with nothing under them.
**Today FAILS** (`file:line`):

| Heading | Hits |
|---|---|
| command | none (control) |
| path | `AGENTS.md:113` |
| skill | `AGENTS.md:113`, `README.md:21`, `skills/dev/SKILL.md:18,21`, `completion.md:29`, `team-merge-gate.md:18` |
| verb | none (control) |
| bare | `AGENTS.md:62,113`, `README.md:21-25,27,28,35,45`, `REVIEW.md:22`, `skills/github/SKILL.md:3,12,14`, `pr-evidence.md:9,17`, `pull-requests.md:15` |
| overlap | `README.md:21`, `skills/dev/SKILL.md:18,24`, `completion.md:9,29`, `head-discipline.md:20` |

### M6. `team` is defined once in `dev` (AC 3.2)
```bash
grep -oE '`team`[^.]{0,80}means[^.]{0,80}playbook' skills/dev/SKILL.md | wc -l
```
Expected: `1`. **Today FAILS:** `0`.
Paper replay: read each changed line from `git diff 7698114 -- . ':!openspec' ':(exclude)skills/{team,learn,discovery,spec-writer,arch-review,cross-review}/**'`. A mention that meant a workflow now says `/dev <playbook>`, "`dev`'s `<x>` playbook" or a `dev` reference file.

### M7. `github` points at `dev` (AC 3.4)
```bash
cd skills/github
sed -n '/^description:/p' SKILL.md | grep -cE 'team.{0,3} playbook'
grep -c 'cross-review-coderabbit' references/pr-evidence.md
grep "caller's triage" references/pull-requests.md | grep -cE 'dev'
```
Expected: `1`, `2`, `1`. **Today FAILS:** `0`, `0`, `0`.
Do not write `` `references/…` `` for a `dev` file here: `check-refs.sh` resolves it inside `github`.
Paper replay: `git diff 7698114 -- skills/github` changes only the names and pointers; no rule, command or exit code differs.

## Story 4: Merge policy keeps its protection

### M8. One `team` entry, `dev` runner paths only (AC 4.1, 4.2)
```bash
P=$(sed -n '/^## Merge policy/,/^## Code Review Rules/p' AGENTS.md)
grep -cE "^An agent merges a PR only under (\`dev\`'s \`team\` playbook|\`/dev team\`|the \`team\` playbook of \`dev\`)" <<<"$P"
grep -c '`team` skill' <<<"$P"
grep -oE 'skills/[a-z-]+/scripts/(test-)?cross-review\.sh' <<<"$P"
```
Expected: `1`, `0`, then exactly `skills/dev/scripts/cross-review.sh` and `skills/dev/scripts/test-cross-review.sh`.
**Today FAILS:** `0`, `1`, then four paths (two under `skills/cross-review/`).

### M9. The rest of the policy is unchanged (AC 4.3, control)
```bash
rest() { sed -n '/^## Merge policy/,$p' | sed -E 's/^An agent merges a PR only under .*(or when the user asks)/\1/; s/(reviewer sandbox and tool limits in ).*(and the merge evidence guards)/\1RUNNER \2/'; }
diff <(git show 7698114:AGENTS.md | rest | sed -n '/^## Merge policy/,/^## Testing/p') <(rest < AGENTS.md | sed -n '/^## Merge policy/,/^## Testing/p') && echo unchanged
```
Expected: `unchanged` (covers the gates, other reservations and Code Review Rules). Today passes.

### M10. The merge gate still refuses the old wording (AC 4.4, control)
```bash
grep -cE 'one that names only .*`team` skill or a bare `team` does not cover it and is a refusal' skills/dev/references/team-merge-gate.md
```
Expected: `1`, with "the retired `team` skill" after implementation (M5 requires the qualifier). The count passes today.
Paper replay of gate 2 on a policy's first sentence:

| Policy says an agent merges under | Verdict |
|---|---|
| "the `team` skill" | refusal |
| "`team`" | refusal |
| this branch's `AGENTS.md` wording | covers the playbook |

## Story 5: checks pass, behaviour unchanged

### M11. AGENTS.md Testing list (AC 5.1, control)
```bash
fail=0
for d in skills/*/; do agentskills validate "$d" || fail=1; done
for c in check-descriptions check-refs check-private; do scripts/$c.sh || fail=1; done
for f in scripts/*.sh skills/*/scripts/*.sh; do bash -n "$f" || fail=1; done
for t in scripts/test-*.sh skills/*/scripts/test-*.sh; do bash "$t" || { echo "FAILED $t"; fail=1; }; done
echo "fail=$fail"
```
Expected: `fail=0`. Today passes. (The list's `grep -rn '<renamed-skill>'` is M5.)

### M12. `dev` changes are wording only (AC 5.2)
```bash
git diff --name-only 7698114 -- skills/dev
```
Expected: a subset of `SKILL.md`, `references/completion.md`, `references/head-discipline.md`, `references/team-merge-gate.md`, plus five files whose only change is a self-reference to a retired skill (review pass 1): `references/playbook-review.md`, `playbook-team.md`, `playbook-learn.md`, `playbook-discovery.md`, `spec-writer.md`. Today passes (empty).
Paper replay: `git diff 7698114 -- skills/dev` only removes the retired entry's wording and defines `team`. Routing, write scopes, gates and who may merge (only the `team` playbook, or the user asking) are as before.
