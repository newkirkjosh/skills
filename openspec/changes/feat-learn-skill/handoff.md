# Handoff: waiting on design approval

- **Layer:** `:catalog` (the only one).
- **Stopped after:** Phase 0. Path is `architectural`, so the owner approves `design.md` before Phase 1. No issue, implementation, push or PR yet.
- **Design review:** Codex, 15 passes (the round limit), converged on `design.md` at `sha256:51135a76…`; ledger at `reviews/feat-learn-skill/review-ledger.md` under the common git dir. A design edit after approval starts a new round.
- **Open for the owner:** the recommendation and the choices named in `design.md` (a `team` coordinator only states lessons; review mode as a reference; the `/dev learn` stop; the `learn-inbox.md` stub).
- **Resume:** on approval, run `dev` for `feat-learn-skill`: Phase 1 (GitHub issue), then Phase 2. Delete this file in that commit.
