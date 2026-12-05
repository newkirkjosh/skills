# Review

**Write scope:** the review ledger in its out-of-tree location (`cross-review-review-continuity.md` says where), scratch prompt and log files, and the runner's own temporary directory (which `mktemp -d` creates under `${TMPDIR:-/tmp}`). Nothing else: the playbook never edits the reviewed work, commits, pushes, posts, replies to or resolves threads, or merges, and it creates no branch, worktree, issue or PR. There is no Scope Brief, change folder, sprint contract, tracker mapping, lifecycle worktree or role spawn: this is not a coordinator run. The terminal report is the Result of `cross-review.md` (Reviewed, Coverage, Dispositions, Unresolved blockers, Evidence), after which the playbook ends.

A direct `/dev review …` request: the other model family reviews a committed change or a draft document read-only, or triage assesses hosted review findings. The caller here is the user: the user applies any fix and does any service write (a reply, a resolve, a post). Everything else, namely the modes, the ledger, the prompt, the run, triage, convergence and the Result, is `cross-review.md`'s; read it and follow it, and restate none of it.

## Step 1: Find the target

Pick the mode from what follows `review`, using the table in `cross-review.md`'s Step 1:

| Request names | Mode |
|---|---|
| a change, branch or worktree | change |
| a draft file | document |
| a PR's hosted review findings | hosted triage |

A bare `/dev review` with no target asks the user for it and writes nothing: it runs no reviewer and creates no ledger, prompt or log file.

## Step 2: Review

Follow `cross-review.md` from its Step 2 for the chosen mode. In change mode, the scope for the prompt is the user's request verbatim, plus a Scope Brief only when the change's own `scope-brief.md` already exists; this playbook writes none. The runner reviews committed changes only: when it refuses a worktree with uncommitted or untracked files, report the review as unavailable with that reason (`cross-review.md`, Unavailable). Never commit, stash or clean to get past it. Hosted triage runs no model and never claims a cross-model pass.

## Step 3: Report and stop

Return the Result. An in-scope blocker is returned open for the user to fix, even when the user says "just fix it"; this playbook does not edit the reviewed work. A reply to a thread, a resolve or a post the user adds is handed back as theirs to do. Its rules end at the Result: a later request is standalone unless the user invokes `dev` again.
