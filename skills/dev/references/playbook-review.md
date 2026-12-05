# Review

**Write scope:** reads only (`git`, `git worktree list --porcelain`, and the `github` skill's reads write nothing), plus the review ledger in its out-of-tree location (`cross-review-review-continuity.md` says where), and the scratch prompt and the log, written as new files in one fresh `mktemp -d` directory, plus the runner's own temporary directory (which `mktemp -d` creates under `${TMPDIR:-/tmp}`), each under a base directory checked to resolve outside the reviewed tree before anything is written (Step 2). Nothing else: the playbook never edits the reviewed work, commits, pushes, posts, replies to or resolves threads, or merges, and it creates no branch, worktree, issue or PR. There is no Scope Brief, change folder, sprint contract, tracker mapping, lifecycle worktree or role spawn: this is not a coordinator run. The terminal report is the Result of `cross-review.md` (Reviewed, Coverage, Dispositions, Unresolved blockers, Evidence), after which the playbook ends.

A direct `/dev review …` request: the other model family reviews a committed change or a draft document read-only, or triage assesses hosted review findings. The caller here is the user: the user applies any fix and does any service write (a reply, a resolve, a post). Everything else, namely the modes, the ledger, the prompt, the run, triage, convergence and the Result, is `cross-review.md`'s; read it and follow it, and restate none of it.

## Step 1: Find the target

Pick the mode from what follows `review`, using the table in `cross-review.md`'s Step 1:

| Request names | Mode |
|---|---|
| a change, branch or worktree | change |
| a draft file | document |
| a PR's hosted review findings | hosted triage |

A bare `/dev review` with no target asks the user for it and writes nothing: it runs no reviewer and creates no ledger, prompt or log file.

Then resolve every input read-only, and pin the version, before `cross-review.md`'s Step 2 (the `github` and `git` reads below write nothing):

- **Change:** find the change's existing worktree, or a worktree checked out on the named branch, with `git worktree list --porcelain` (never `wt list`, which writes its cache and config; never create, recreate or switch a worktree). None found: ask the user for a worktree path and write nothing. The base ref is the one the user names, else `origin/<default>` as the repository currently has it (this playbook runs no fetch; the Result's merge base shows what was reviewed against). The reviewed version is the head SHA from the runner's header line.
- **Document:** the named file's path. The reviewed version is the digest from the runner's header line.
- **Hosted triage:** read the PR's head SHA, then every review thread, review body and comment for it through the `github` skill's mechanics (complete pagination, head-scoped), keeping each source URL. Pin that head SHA; if the head moves while reading, re-read for the new head. Reply, resolve and post nothing.

## Step 2: Review

Follow `cross-review.md` from its Step 2 for the chosen mode, with those inputs. Run the runner with `GIT_OPTIONAL_LOCKS=0` in its environment (`GIT_OPTIONAL_LOCKS=0 bash <dev-dir>/scripts/cross-review.sh …`) so its `git status` checks refresh no index. Before writing anything, resolve to a real absolute path each base directory that will hold a file this playbook writes besides the ledger (which stays out of tree): the one for the scratch prompt file and the log the run redirects to, and the directory the runner's `mktemp` will use (`$TMPDIR` when it is set and absolute, else the system default; a relative `TMPDIR` is unset for the run, because `mktemp` would return a relative path that the runner reuses after changing directory). Check that each lies outside the reviewed worktree (in document mode, outside the document's directory tree). If one does not, put it in, and set `TMPDIR` to, an absolute directory that resolves outside, or, when none is available, report the review as unavailable with that reason (`cross-review.md`, Unavailable): otherwise those files land in the reviewed tree, a write outside the scope that also makes the runner's initial or final status check fail. Then create one fresh scratch directory in the checked prompt-and-log base with `mktemp -d` and write the scratch prompt and the log as new files inside it, never reusing an existing prompt or log path: a reused path could be a symlink into the reviewed tree, and `> <log>` would truncate its target before the runner's checks. In change mode, the scope for the prompt is the user's request verbatim, plus a Scope Brief only when the change's own `scope-brief.md` already exists; this playbook writes none. The runner reviews committed changes only: when it refuses a worktree with uncommitted or untracked files, report the review as unavailable with that reason (`cross-review.md`, Unavailable). For a runner `STATUS=ERROR` naming a setup error, rerun after fixing it only when the fix stays within the write scope above; installing a tool or changing configuration (a missing `jq`, say) does not, so report the runner's message to the user and record the review as unavailable with that reason (unmet coverage, never a pass). Never commit, stash or clean to get past it. Hosted triage runs no model and never claims a cross-model pass.

## Step 3: Report and stop

Return the Result. An in-scope blocker is returned open for the user to fix, even when the user says "just fix it"; this playbook does not edit the reviewed work. A reply to a thread, a resolve or a post the user adds is handed back as theirs to do. The shared procedure's convention learning never edits here: a missing convention in a rules file (e.g. `REVIEW.md`), or any other file outside the write scope, is recorded as a proposed clarification in the ledger and returned in the Result for the user to apply. This playbook's rules end at the Result: a later request is standalone unless the user invokes `dev` again.
