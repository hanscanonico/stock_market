# 0005 — Claude arena agents decide before the engine runs

- Status: Accepted
- Date: 2026-10-28

## Context

STO-28 adds Claude house agents (Haiku, Sonnet, Opus × four horizons) to the
Alpha Arena. Their ranking comes from a synchronous Messages API call that can
take minutes, fail, time out, or return an invalid reply. Strategies, though,
are scored inside `RebalanceService`, under `round.with_lock`, and ADR 0003
forbids external I/O there. A plain strategy that called the API from `score`
would hold a row lock across a network round trip and couple the round's
atomic unit to Anthropic's availability.

The rebalance plan also treats an empty ranking as "sell the whole book", so a
strategy that failed by returning nothing would liquidate on every outage.

## Decision

- **The `Arena::Decision` row is the only seam.** `Arena::DailyJob` runs a
  pre-pass before the per-agent loop: for each active Claude agent that trades
  today (`Agent#trades_on?`: its round opens or a rebalance is due),
  `Arena::ClaudeDecisionService` builds the brief, calls the model and persists
  one decision per (agent, as-of date). Under the lock,
  `Arena::Strategies::Claude#score` only reads that row.
- **At most one decision per agent and day.** A unique index on
  `(arena_agent_id, as_of)` plus an existing-row check make a job re-run free:
  no second bill, no changed picks. A failed decision is final for the day too.
- **Failure holds the book.** API errors, a missing key, malformed or
  hallucinated replies all record a `failed` decision (reported to Sentry) and
  never raise. With no succeeded decision the strategy ranks the agent's
  current open positions, so the rebalance sells nothing and buys nothing. A
  round that opens without a decision stays in cash.
- **A key or account failure stops the pre-pass and records nothing.** A
  missing, revoked or invalid key, an empty credit balance, a billing error or
  a reached spend limit (`AnthropicClient.account_failure?`) fails every later
  call the same way. The service raises `AccountUnavailableError`, the job asks
  no further agent and sends one Sentry event listing the agents that hold.
  With no decision row, the agents hold as above, and a re-run once the key or
  credit is fixed asks again instead of finding a final failed decision.
- **The model only chooses from a bounded shortlist.** The brief is the top
  picks of six deterministic house strategies plus the agent's holdings, with
  features read from `RecentWindowService` (no lookahead). Replies are filtered
  to shortlist symbols, deduplicated and capped at `top_n + hysteresis band`.
  The exact payload sent is stored on the decision for audit.
- **One prompt for every model.** `Arena::DecisionPrompt::SYSTEM`, the schema
  and the effort level are shared, so the leaderboard compares models, not
  setups. The model id lives in each registry entry's defaults.

## Consequences

- The daily run makes at most 18 synchronous calls, sequentially, before any
  round is touched; a slow model delays the run but never holds a lock.
- Claude entries are `house_only` in `Arena::StrategyRegistry`: the user agent
  form hides them and `Arena::Agent` rejects them for user-owned agents, so
  users cannot spend the owner's API budget.
- The model id is read from the registry when a round opens. The round keeps it
  to its end, read back from its first succeeded decision
  (`Arena::Decision.models_of`), so a finished round is the result of one model.
  A new generation therefore starts with the shortest rounds, which show within
  days whether it answers, before the yearly ones open.
- A model that never answered holds no round: put the older id back in the
  registry and the next decision uses it. A model that is retired during a round
  makes its calls fail until the round ends, which Sentry reports.
- Claude Opus 5.6 refuses accounts with zero data retention: the API must be
  allowed to keep requests for its usual 30 days. They hold market data only.
- No refusal fallback is configured: a fallback model would break the
  controlled comparison. A refusal is just another failed decision.
- When a monthly round ends, each of the three models also writes its own words
  for a letter on it: three more calls a month, at most two a day with a retry
  and six in all, at the same effort and with no fallback either
  ([ADR 0054](0054-what-decided-a-round.md)).
