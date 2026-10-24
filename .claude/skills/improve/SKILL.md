---
name: improve
description: Orchestrate repo improvements through Opus subagents — scout tasks, run the implement→adversarial-review pipeline (one PR per task), merge only with the user's authorization. Use when the user asks to improve the app, run an improvement batch, work through a backlog, or invokes /improve (optionally with a focus area or "overnight until <time>").
---

# /improve — delegated improvement pipeline

The session model (often Fable) is the ORCHESTRATOR: it never implements. Coding, review,
research and QA go to Opus subagents at medium effort. Main-loop work is only: choosing
tasks, launching workflows, reading structured verdicts, merging, cleanup, and summaries.

## Loop

1. **Scope.** Given concrete tasks, go to 3. Given a broad goal (or none), spawn 2–4
   read-only Opus scouts over distinct areas (user-facing UX, tech health, data/jobs
   reliability, test quality — pick lenses that fit the goal). Each returns 5–8 items with
   diff-concrete specs: title, value, files, spec, verification, risk, size (S/M, one
   agent ≤90 min).
2. **Triage.** Pick disjoint items — no two tasks in one batch may share a hot file
   (`db/schema.rb` via migrations, `config/routes.rb`, `app/models/user.rb`, shared spec
   support, CLAUDE.md). Write each spec to a scratchpad file the task brief points at.
   Check `git worktree list` and dirty sibling worktrees first; never scope into an area
   another session owns.
3. **Batch.** `Workflow({ name: 'improve', args: { tasks: [{slug, task, reviewNote}...] } })`
   — 4–6 tasks per batch. Each task becomes one PR by an `implementer` agent,
   adversarially reviewed in the same worktree by a `reviewer` agent (both in
   `.claude/agents/`, Opus at medium effort). Each worktree gets its own test DB through
   `TEST_ENV_NUMBER`, so batches run in parallel safely.
4. **Merge.** Read verdicts from the workflow journal. **Merge only if the user has
   authorized merging** (e.g. "merge it yourself"); otherwise leave PRs open. Merge
   sequentially: `gh pr merge N --squash`; on a stale-branch error `gh pr update-branch N`,
   wait ~25s, retry. After each merged branch:
   `git -C <main checkout> worktree remove .claude/worktrees/improve-<slug> --force`,
   delete the local branch, and drop its test DBs
   (`TEST_ENV_NUMBER=_<slug> RAILS_ENV=test bin/rails db:drop` from the main checkout).
5. **Repeat** while there are tasks and time. After UI-touching batches, run a browser QA
   agent (`bin/dev` + Chrome/Playwright MCP) over the touched pages and read screenshots
   as images — specs pass blank layouts. Feed findings into the next batch.
6. **Wrap.** Summarize merged PRs by theme; record durable findings in memory.

## Hard rules

- Nothing merges without both: implementer's gate green (RuboCop + targeted specs) AND
  reviewer approve.
- Reviewers verify claims independently — revert-run-restore for tests, re-record for
  measurements — and may push small fixes; fundamental problems are rejected, never
  rewritten in review.
- An honest "this task is wrong / already done" report is a good outcome, not a failure.
- No attribution trailers or generated-with footers anywhere — the user is the sole author.
- Migrations and Stripe/billing handlers are one-per-batch and always get a `reviewNote`
  pointing at the relevant ADR in `docs/adr/`.
