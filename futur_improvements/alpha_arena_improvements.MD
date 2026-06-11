# Alpha Arena Expansion — Phased Roadmap

## Context

Alpha Arena (`/alpha-arena`) shipped Phase 1 (12 house agents, leaderboard) and Pro user-created agents. This plan takes it from "working competition" to a flagship feature: richer strategies, a market benchmark, analytics depth (charts, risk stats, head-to-head), growth loops (SEO, follows, digests), and a Claude-powered house agent. User approved the **full scope including the LLM analyst agent**.

Conventions throughout: `self.call` services, read-side presenters, Hotwire-first (lazy Turbo Frames over Streams/Stimulus), en+fr locales for every string, RSpec+FactoryBot (no "when" in `it`), new Stimulus controllers need a `js: true` system spec.

## Key design decisions (settled — don't relitigate)

- **Risk stats computed on read** in a service + `Rails.cache` (keyed round id + latest snapshot date); no new columns, no settlement backfill.
- **Benchmark ghost** reads the `market-baseline-<horizon>` agent's current-round snapshot (same pattern as `LeaderboardPage#portfolio_value`), cached 1h. No denormalization.
- **Trade feed = lazy-loaded Turbo Frame**, server-rendered. Trades only happen in the 06:00 daily job; real-time push is overkill.
- **OG share card = dynamic-text meta tags** via existing `SeoHelper`; no image generation pipeline.
- **Composite strategy blends percentile ranks**, not raw scores (child score scales are incomparable).
- **LLM agent uses `claude-sonnet-4-6`** via the official `anthropic` Ruby gem (~$0.02/day at 1 call/day); model id stored in agent `config["model"]` so it's switchable without deploy.
- **New static routes** (`hall-of-fame`, `compare`, `trades`) must be declared **above** `get "alpha-arena/:slug"` at `config/routes.rb:38`, and added to `Arena::Agent::RESERVED_SLUGS` (`app/models/arena/agent.rb:31`).
- **New house agents seed at all 4 horizons** (consistent with `BootstrapService`), except `llm_analyst` = week only.

---

## Phase 0 — Fix RebalanceService N+1 (P0, effort S)

- New `app/services/arena/latest_prices_service.rb`: `call(asset_ids:, on:)` → `{asset_id => close}` via one `SELECT DISTINCT ON (asset_id) ... WHERE date <= ? ORDER BY asset_id, date DESC`.
- `app/services/arena/rebalance_service.rb`: build the hash once from held+target ids; `price_on` becomes a lookup.
- Also reuse it in `Arena::AgentPage#positions` (same per-position N+1, `app/presenters/arena/agent_page.rb:34`).
- Specs: new service spec; extend `rebalance_service_spec.rb` asserting identical trades.

## Phase 1 — Six new strategies + reseed (effort M)

New files in `app/models/arena/strategies/` (subclass `Base`, implement `score(values_by_asset, as_of)` best-first); register each in `app/models/arena/strategy_registry.rb`; add keys to `BootstrapService::STRATEGY_KEYS`.

| Key | Logic | Params |
|---|---|---|
| `bollinger_breakout` | score = (close − upper band) / band width; buy upside breakouts | top_n, period(20), std_dev(2) |
| `dog_of_week` | score = −(lookback return); buy worst laggards | top_n, lookback(5) |
| `goldbug` | momentum within `universe_category: "commodity"` (already supported by `UniverseService`) | top_n, lookback |
| `crypto_degen` | short momentum × volatility within `universe_category: "crypto"` | top_n, lookback |
| `market_baseline` | deterministic buy-and-hold of fixed broad-market symbols (whitelist in defaults); seed `frictionless: true` so the benchmark is fee-clean | top_n |
| `all_weather` | lowest-volatility pick per category, equal weight | top_n |

- Bollinger via `Indicators::SeriesResolverService` (verify exact `kind` key; RSI precedent in `oversold_rsi.rb`).
- All strategies remain user-selectable in `AgentForm` (more fun).
- Specs: one per strategy + bootstrap idempotency. i18n: labels/descriptions en+fr.

## Phase 2 — Benchmark ghost (effort S)

- New `app/services/arena/benchmark_service.rb`: `call(horizon:)` → market_baseline agent's current-round return % (nil-safe before first round), `Rails.cache` 1h.
- Leaderboard header per tab: "Market: +X.X%"; optional per-row delta. Agent page: "vs market" chip.
- Modify: `leaderboard_page.rb`, `agent_page.rb`, `app/views/arena/_leaderboard.html.erb`, `show.html.erb`, locales. Specs: service + presenter + a line in `spec/system/arena_spec.rb`.

## Phase 3 — Equity-curve charts (effort M)

- New **generic** `app/javascript/controllers/line_chart_controller.js` reading `datasets`/`labels` JSON values; `disconnect()` destroys chart. **Do not copy** the 33-controller zoom-event mesh (known debt). Register in `controllers/index.js`.
- New `app/services/arena/equity_curve_service.rb`: `{labels:, datasets:}` from round snapshots. New `app/views/arena/_equity_chart.html.erb`; expose via `agent_page.rb`.
- Specs: service spec + **`js: true`** `spec/system/arena_chart_spec.rb` (project rule).

## Phase 4 — Risk stats (effort M)

- New `app/services/arena/round_stats_service.rb` → struct: `max_drawdown_pct`, `volatility` (stdev daily snapshot returns ×√252), `sharpe` (rf=0), `win_rate`, `best_trade`, `worst_trade`, `closed_trades_count`. Return nils below min sample (<5 snapshots) — day-horizon rounds will correctly show nils.
- Surface as a stats grid on `show.html.erb` via memoized `agent_page.rb#stats`.
- Specs: hand-computed fixtures (math-bug hotspot). i18n: labels + tooltips.

## Phase 5 — Hall of Fame (effort M)

- Migration: `add_index :arena_rounds, [:horizon, :rank, :started_on]`.
- New `app/presenters/arena/hall_of_fame_page.rb` (settled rank-1 rounds grouped by horizon, win streaks computed in Ruby) + `app/views/arena/hall_of_fame.html.erb`.
- Route `get "alpha-arena/hall-of-fame"` above `:slug`; add to `RESERVED_SLUGS`; nav link on index; trophy/streak badges from `agent.wins`; `set_seo`.

## Phase 6 — Live trade feed (effort S/M)

- Migrations: index `arena_positions.entry_date` and `.exit_date`.
- New `app/presenters/arena/trade_feed.rb` (last ~30 buys/sells across `active.listed` agents) + `_trade_feed.html.erb` rendered by a `trade_feed` action; index embeds `turbo_frame_tag "arena-trade-feed", src:, loading: :lazy`. Route above `:slug`.

## Phase 7 — Head-to-head compare (effort M/L)

- New `app/presenters/arena/compare_page.rb` — `build(a:, b:, viewer:)` reusing `AgentPage` visibility scoping; overlaid equity curves (Phase 3 service, two datasets), side-by-side `RoundStatsService`, holdings overlap (Phase 0 `LatestPricesService`).
- `app/views/arena/compare.html.erb` with two plain GET selects (no Stimulus). Route above `:slug`, `RESERVED_SLUGS`, "Compare" links, `set_seo`. Redirect to index on missing/invalid slugs.

## Phase 8 — Clone & tweak / fork (effort S)

- `Arena::AgentsController#new` accepts `?source=<slug>` (visible-to-viewer check), prefills `AgentForm` with source strategy_key + config. Creation path unchanged → Pro gating via existing `require_agent_creation` applies automatically.
- "Fork this agent" button on `show.html.erb` (free users hit existing upsell redirect).

## Phase 9 — Composite strategy builder (Pro, effort L)

- New `app/models/arena/strategies/composite.rb`: config `{child_a:, child_b:, weight_a:, top_n:}`; children run at **registry defaults** (minimal-viable); blend percentile ranks `w*rank_a + (1-w)*rank_b`; missing assets get worst rank. Exclude `composite` and `llm_analyst` as children.
- Registry entry (params: top_n, weight_a 0–100 default 50); child selects added to `_form.html.erb` group + `arena_agent_form_controller.js` toggle; permit `child_a/child_b` in `config_keys`; validate child keys at creation.
- Specs: blending math, form presenter, `js: true` system spec creating a composite agent.

## Phase 10 — Growth loops (effort M)

- **SEO**: `set_seo` + light `json_ld` on show/hall-of-fame/compare; dynamic-text OG (agent name, return, rank). Add `/alpha-arena`, hall-of-fame, and each `active.listed` agent slug to `GenerateSitemapJob` (mirror the symbols loop ~line 33).
- **Follow + weekly digest**: migration `arena_agent_follows` (user_id, arena_agent_id, unique composite index); model `Arena::AgentFollow`; `Arena::FollowsController` create/destroy (plain form POST); follow button on agent page. `ArenaDigestMailer` + `Arena::WeeklyDigestJob` modeled on the indicator-alert mailer pattern; schedule Monday 08:00 in `config/recurring.yml`.
- **Auto-tweet**: light `lib/tasks/arena.rake` → `arena:weekly_winner_summary` printing the winner blurb for the existing tweet-vantage flow. No Twitter API.

## Phase 11 — LLM analyst agent (effort L)

- Gemfile: official `anthropic` gem. Key in credentials (`anthropic.api_key`), both env files as needed.
- New `app/services/arena/llm_picker_service.rb`:
  1. Pre-filter universe to ~40 candidates (5d/20d return, RSI) to bound tokens; compact table prompt.
  2. `messages.create(model: "claude-sonnet-4-6", max_tokens: 1024, ...)` requesting strict JSON `{"picks": [...], "rationale": "..."}` (use structured output / json_schema if available on the SDK version).
  3. Validate symbols against candidates, truncate to top_n; cache parsed result in `Rails.cache` keyed `arena:llm_picks:<date>`, ~26h TTL (idempotent DailyJob reruns).
  4. Any API/parse failure → log, return nil.
- New `app/models/arena/strategies/llm_analyst.rb`: delegates to picker; on nil returns current open holdings ("hold" fallback; empty on a brand-new round → buys next day).
- Bootstrap one agent `llm-analyst-week` (week horizon, public). Add a `house_only` flag to `StrategyRegistry::Entry` consumed by `AgentForm` so users can't create LLM agents (cost control) — also reuse to exclude from composite children.
- Surface cached rationale on the agent page ("Today's thesis").
- Specs: picker with SDK fully stubbed (happy path, malformed JSON, hallucinated symbols, API error), hold-fallback strategy spec, bootstrap spec.

---

## Verification

```bash
bundle exec rspec spec/models/arena spec/services/arena spec/presenters/arena
bundle exec rspec spec/system/arena_spec.rb spec/system/arena_agents_spec.rb spec/system/arena_chart_spec.rb
bundle exec rubocop -A && bundle exec rspec    # full suite before merge

bin/rails runner 'Arena::BootstrapService.call'      # idempotent reseed
bin/rails runner 'Arena::DailyJob.perform_now'       # simulate daily cycle
bin/rails runner 'GenerateSitemapJob.perform_now'    # then grep sitemap for alpha-arena
```

Manual via `bin/dev`: `/alpha-arena` (tabs, market ghost, lazy trade feed), a `market-baseline-*` page (flat curve, ~0 stats), `/alpha-arena/hall-of-fame`, `/alpha-arena/compare?a=..&b=..`, fork as free user (subscription redirect) and Pro, composite creation, follow + mailer preview, llm-analyst thesis. Check `?locale=fr` for every new string.

## Critical files

- `app/models/arena/strategy_registry.rb`, `app/models/arena/agent.rb` (RESERVED_SLUGS:31)
- `app/services/arena/rebalance_service.rb`, `bootstrap_service.rb`
- `app/presenters/arena/agent_page.rb`, `leaderboard_page.rb`
- `config/routes.rb:34-38` (static routes above slug catch-all), `config/recurring.yml`
- `app/views/arena/` + `config/locales/en.yml` / `fr.yml`
