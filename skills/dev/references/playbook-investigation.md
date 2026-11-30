# Investigation

**Write scope:** none. Read only; no repository or external-service writes, branches, worktrees, issues, commits or pushes, even for an existing change.

Read the relevant source, docs and available evidence to answer the explanation or feasibility question (the old `spike` path). Establish facts through read-only inspection; name assumptions and unavailable evidence. If a check would write or run an application with uncertain side effects, leave it unrun and explain what evidence is needed. Do not recreate a missing worktree or reconstruct a folder.

A structure question ("how should I structure X", "where should Y live", "recommend a boundary for Z") reads `arch-review.md` and follows it: return its recommendation (at least two options in a trade-off table, the choice and what it sacrifices) and stop, writing nothing; its design goes in no file or change folder.

Do not enter `lifecycle.md`. Answer and stop. A later implementation request needs its own dev invocation.
