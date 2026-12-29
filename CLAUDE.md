# Rails Project Guide

## Commands
- Setup: `bin/setup`
- Run App: `bin/dev`
- Tests: `bundle exec rspec` (or `bin/rspec` — bare `rspec` activates the wrong json gem and fails to boot)
- Single spec: `bundle exec rspec spec/path/to_spec.rb:42`
- Everything CI checks, in one run: `TEST_ENV_NUMBER=<n> bin/gate`, with a number no other session uses. It waits while another worktree's gate runs, so never start several full suites by hand. `CLOCK_AT=<date or time>` runs the specs alone, as if on that date
- Linting: `bundle exec rubocop -A`
- Security scan: `bundle exec brakeman`
- Translations: `bundle exec i18n-tasks missing` (every key in `en` and `fr`)
- Model vs database constraints: `bundle exec database_consistency -c .database_consistency.todo.yml` (the todo file lists accepted findings; shrink it, never grow it)

## Standards & Conventions
- **Ruby Version**: 4.0.10
- **Rails Version**: 8.0+
- **Database**: PostgreSQL. The schema is in `db/structure.sql`; there is no `db/schema.rb`
- **Views**: Hotwire (Turbo/Stimulus). Avoid custom JS unless necessary.
- **CSS**: Native CSS with utility-first design system (see CSS Architecture below)
- **Pagination**: Use `Pagy` - `@pagy, @records = pagy(scope)`

## Code Organization
- **Services** (`app/services/`): Business logic with `self.call` pattern, organized in domain namespaces (e.g. `Assets::`, `Charts::`, `Currencies::`, `Indicators::`, `Investments::`)
- **Presenters** (`app/presenters/`): Read-side view models that assemble everything a single controller action's view needs (see Presenter Pattern below)
- **Models** (`app/models/`): ActiveRecord models and plain Ruby domain objects (value objects, config structs)
- **Concerns**: Model concerns in `app/models/concerns/`, service concerns in `app/services/concerns/`, job concerns in `app/jobs/concerns/`

### Service Pattern
```ruby
class MyService
  def self.call(args)
    new(args).call
  end

  def initialize(args)
    @args = args
  end

  def call
    # return result
  end
end
```

**Naming**: Every service class must end in `Service` (e.g. `Assets::SyncService`, `Indicators::ChartDatasetsService`). Enforced by the custom `Rails/ServiceClassSuffix` RuboCop cop. Concerns in `app/services/concerns/` are exempt. Plain Ruby domain objects (value objects, config structs) belong in `app/models/`, not `app/services/`.

### Presenter Pattern
Use a **presenter** (view model) when a controller action needs to assemble a lot of read-side data for its view — params + current user's abilities in, a single object the view reads from out. Presenters orchestrate services and queries but **perform no writes or side effects**; that distinction is what separates them from services.

- Location: `app/presenters/`, in domain namespaces (e.g. `app/presenters/assets/show_page.rb` → `Assets::ShowPage`)
- Entry point: `self.build(...)` returning a presenter instance the view reads via methods/attributes
- The controller assigns one ivar (`@show = Assets::ShowPage.build(...)`) and the view reads `@show.x` — avoid fanning many ivars out of the presenter
- Do **not** suffix with `Service` and do **not** place in `app/services/`; presenters are read-side view models, not business-logic services
- Authorization gating that only shapes what the view displays (e.g. clamping history range, hiding currency options for non-pro users) belongs in the presenter, fed by the passed-in `Ability`

```ruby
class Assets::ShowPage
  def self.build(params:, ability:)
    new(params: params, ability: ability)
  end

  def initialize(params:, ability:)
    @params = params
    @ability = ability
  end

  # expose computed/assembled values as methods the view reads
  def chart_data = @chart_data ||= Charts::DataBuilderService.call(...)
end
```

## Authentication & Authorization
- **Devise** for authentication (with confirmable)
- **Google sign-in** through Devise `omniauthable` (`omniauth-google-oauth2`): `Users::OmniauthCallbacksController` → `Users::GoogleSignInService`, linked by `users.google_uid`. Needs `GOOGLE_CLIENT_ID`/`GOOGLE_CLIENT_SECRET` in `.env`; without them the buttons are hidden. Redirect URI: `https://vantage-ledger.com/users/auth/google_oauth2/callback`
- **AI assistants** connect at `/mcp`, by signing in through Doorkeeper (`/oauth/*`) or with an access token: read `docs/adr/0035-ai-assistants.md`
- **CanCanCan** for authorization
- User roles: `user` (default), `admin`. An admin sets them at `/admin/users`; the first admin is made in the console: `user.update!(role: :admin)`
- Admin controllers inherit from `Admin::BaseController`

## Background Jobs
- **SolidQueue** (database-backed, runs inside Puma in production via `SOLID_QUEUE_IN_PUMA`)
- Jobs in `app/jobs/`
- **Named lanes** (`config/queue.yml`): route every job with `queue_as` — `critical` (money/time-sensitive: Stripe webhooks, Arena round opening, plus the `QueueLagWatchdogJob` that alerts when another lane stops draining), `notifications` (user-facing email), `arena` (heavy daily orchestration), `imports` (slow market-data I/O against Yahoo), `quotes` (live prices of the pages being looked at, `docs/adr/0026-live-quotes.md`), `maintenance` (housekeeping), `backtests` (Arena backtest replays, one at a time), or `default`. A dedicated worker pool serves `critical` alone, another serves `backtests` alone, and a bulk pool serves the rest, so the import fan-out and notifications can never delay critical work and a long replay never delays either (see `docs/adr/0001-market-data-freshness.md` and `docs/adr/0013-arena-backtest-engine.md`)
- In development, jobs run inline via `:async` adapter — no separate process needed

## Feature flags
- **Flipper** (`docs/adr/0011-feature-flags.md`): check with `Flipper.enabled?(:feature, Flipper::Actor.new(key))`, switch at `/admin/flipper` (admins only). The UI has no button to create features: add the one your code reads in a migration
- **Every feature is on in specs** (`spec/support/features_on_by_default.rb`), so removing a flag changes no spec but its own. Never enable one in a spec or a shared context
- **The PR that adds a flag tests both states** of everything the flag changes: on by default, off in examples that call `Flipper.disable(:feature)`, deleted with the flag. `spec/features_on_by_default_spec.rb` fails for a flag without any, so code names it with a symbol: `Flipper.enabled?(:feature)`

## Production (self-hosted, Docker Compose)
- **App**: `https://vantage-ledger.com`, served from a home mini PC via Cloudflare Tunnel (no open ports; `cloudflared` runs in the compose stack)
- **Stack**: `docker-compose.yml` at repo root — `app` (existing Dockerfile, Puma on 8080 with `SOLID_QUEUE_IN_PUMA=1`), `db` (Postgres 17, four databases: primary + `_cache`/`_queue`/`_cable`, created by `deploy/initdb/create_databases.sql`), `cloudflared`. Dependabot raises the versions of the last two once a month, and CI runs the specs on that same `db`. Before merging one of the tunnel, read its [open issues](https://github.com/cloudflare/cloudflared/issues): no check would notice damaged downloads
- **Deploy**: automatic — the CI `deploy` job runs `bin/deploy` on the mini PC after every green run on master (one at a time: a merge whose run was `cancelled` while waiting is tested and deployed by the next one), through a self-hosted GitHub Actions runner (`~/actions-runner`, label `vantage-prod`, systemd service `actions.runner.hanscanonico-stock_market.mini-pc`, installed with `bin/setup_runner`; it refuses every job but those of a run on master, `deploy/runner/only_deploys.sh`). `bin/deploy` does git fetch (authenticated with the job token via `GITHUB_TOKEN`, since the host's `gh` credential lives in a keyring that is locked without a desktop session) + fast-forward to `DEPLOY_REF`, build, `db:migrate db:setup_solid`, restart, health-check `/up` on the host and at the public address; run it by hand on the host as a manual fallback
- **Logs**: `docker compose logs -f app`
- **Console**: `docker compose exec app bin/rails console`
- **Read-only SQL** (from a dev machine): `bin/prod_sql "SELECT ..."`, `-d queue|cache|cable` for the Solid* databases, or SQL on stdin. Runs as the `read_only` role (`pg_read_all_data`, read-only transactions, 30s statement timeout), so it cannot write
- **Secrets**: in the gitignored `.env` (see `.env.example`) — `POSTGRES_PASSWORD`, `RAILS_MASTER_KEY`, `RESEND_API_KEY`, `CLOUDFLARE_TUNNEL_TOKEN`, optional `SENTRY_DSN`/`POSTHOG_*`. No Redis anywhere — cache/queue/cable are all Solid* on Postgres
- **Backups**: `bin/backup_db` nightly (systemd timer) → `~/backups/`, 14-day rotation. Each is restored once before it counts, and `DatabaseBackupCheckJob` alerts if a night leaves none. To restore one: `docs/adr/0037-restored-backups.md`. `bin/copy_backup` sends each to a bucket once `.env` names one; that, and the steps for a new server: `docs/adr/0043-backups-elsewhere.md`
- **Email**: Resend via SMTP, from `noreply@vantage-ledger.com`
- **Credentials**: Separate per environment — `credentials.yml.enc` (dev) and `credentials/production.yml.enc` (prod), each with its own master key

## Testing Rules
- Use **RSpec** for all tests
- Use **FactoryBot** for test data
- New features need corresponding System Specs
- Use `find_each` for large dataset iteration in specs
- Shared example groups live in `spec/support/shared_examples/` (auto-loaded)
- Use factory `:stock_value` (not `:asset_value`) to create `Assets::Value` records; associate via `asset:` param
- Any new Stimulus controller must ship with a `js: true` system spec covering its user-visible behavior
- A spec that reads the clock passes on any day: a Monday, January 1, the last day of a month. Try it with `CLOCK_AT=<coming date> bundle exec rspec -r ./spec/clock_at.rb <files>`, or set the date with `travel_to`
- `.github/workflows/coming-dates.yml` runs the suite each Sunday as if on three coming dates. A failure there is a spec that will block deploys on that date: fix it before
- `TEST_ENV_NUMBER=<n> bin/break_lines` breaks each changed Ruby line in turn and lists the breaks no spec notices. Run it after changing a condition or a calculation (`--only <file>`, `--shard 1/4`; about 3 seconds a break). It runs the file's own spec and the changed ones without a browser: name others as arguments
- Never use "when" in `it` descriptions — move the condition into a wrapping `context` block instead (RSpec/NoWhenInIt)

## Domain Notes
- Asset data comes from Yahoo through one price source, the in-app Ruby client `PriceSources::YahooService`; read `docs/adr/0010-fetch-yahoo-prices-from-ruby.md` before changing it. There is no Python in the app or the image
- Asset categories: `stock`, `index`, `crypto`, `foreign_exchange`, `commodity`, `interest_rate`, `etf`
- Symbol data lives in `config/symbols/<category>.yml`, loaded at boot via the thin loader modules in `app/models/concerns/symbols_names/` (e.g. `SymbolsNames::StockNames`). An optional `name_fr` is the name shown on French pages: display `asset.processed_name`, never `asset.name`. `in_text` and `in_text_fr` are what a sentence calls it, with its article ("the CAC 40", "l'or"): write `asset.name_in_text` there. Every index and commodity has both
- A company that is gone but still quoted (bankrupt, seized, collapsed) carries a `fate:` (`kind`, `year`) in its symbol entry, read through `AssetFate`: its page says what happened and the Arena skips it
- Stored bars follow Yahoo: read `docs/adr/0009-stored-bars-follow-the-source.md` before changing `Assets::SyncService` or `PriceSources::YahooChartRowsService`. A symbol Yahoo stops quoting moves to its successor through `config/symbols/successors.yml` plus a data migration; `bin/rails data:refresh_history` re-fetches every asset's full history. A company bought out for cash leaves its category file and goes in `config/symbols/takeovers.yml`, which pays Arena holders the deal price (`docs/adr/0016-cash-takeovers.md`)
- Indicators are defined once in `config/indicators.yml` and read through `IndicatorConfig`; calculators return `{ output_name: [values] }`. `spec/models/indicator_registry_contract_spec.rb` holds every entry to its declared outputs and warmup (see `docs/adr/0006-indicator-definitions.md`)
- Adding a paned indicator touches six files: its calculator in `app/services/indicators/` and the calculator's spec, its `config/indicators.yml` entry (`outputs`, periods with a `palette`, `datasets` unless it draws one `value` line, `paned: true` with `pane` settings), its `assets.show.<kind>` keys in `en.yml` and `fr.yml`, and a row in `spec/system/indicator_chart_panes_spec.rb`. Views, Stimulus, CSS and plan rules follow from the entry; the contract spec rejects an incomplete one

## Asset Architecture
- Uses Rails **`delegated_type`** pattern: `Asset` is the shared record (single `assets` table), each type (`Assets::Stock`, `Assets::Crypto`, etc.) has its own slim table with only type-specific columns
- `Asset` (`app/models/asset.rb`) holds all shared columns: `symbol`, `name`, `description`, `currency`, `current_price`, `last_synced_at`, etc.
- 7 assetable types: `Assets::Stock` → `stocks`, `Assets::Crypto` → `cryptos`, `Assets::Index` → `indexes`, `Assets::ForeignExchange` → `foreign_exchanges`, `Assets::Commodity` → `commodities`, `Assets::InterestRate` → `interest_rates`, `Assets::Etf` → `etfs`
- `Assets::Value` and `WatchlistItem` have a plain `belongs_to :asset` (no polymorphism)
- Per-type models include the `Assetable` concern, which delegates only `asset_values` to `asset`: read shared columns on the `Asset`
- `Asset::CATEGORIES` is the canonical list; use `Asset.find_by_symbol`, `Asset.by_type(category)`, `Asset.all_defined_symbols`
- `ForeignExchange` retains `base_currency` / `quote_currency` on its own table; all other type tables have only `id` + timestamps

## Funnel analytics
- Funnel events go through `Funnel::TrackService`, never straight to PostHog: it holds the list of events and the consent gate. Read `docs/adr/0008-funnel-events.md` before adding one
- Link to the pricing page with `paywall_link_to`; a plain `link_to` loses paywall views to Turbo's hover prefetch

## Comments
**Hard rule: the default is no comment.** A comment block is at most 2 lines, enforced for Ruby by `Style/CommentBlockLength` and for CSS, JS, ERB and `bin/` scripts by `bin/comment_lint` (Stop hook and CI; no exclusions, no todo file). Prefer a better name, a smaller method or an extracted constant. No class or method docs that paraphrase the name or signature; long rationale belongs in an ADR (`docs/adr/`), pointed to in one line.

**Comment only what the code cannot say:**
- A non-obvious constraint or invariant (`must exceed FULL_IMPORT_TIMEOUT or the semaphore expires mid-import`)
- A cross-file coupling (`keep in sync with cookie_consent_controller.js, which sets this cookie`)
- A deliberate choice that looks like a bug (`population variance (÷N), not sample — standard for Bollinger Bands`)
- A domain fact with no home in the code (a formula's source, a provider quirk)

**Never:** restate the next line, label a step or section, divide a file with banners, narrate history or talk to the reviewer (that belongs in the commit or PR), or document a self-evident return value.

**Restating comments are the most common offense, and no linter catches them.** Delete the comment if the code beside it says the same thing:
- `<%# Price hero %>` above the price hero, `/* Primary button */` above `.btn-primary`: section and selector labels
- `# Data lives in config/symbols/stock.yml` above `SymbolsNames.load_names("stock")`: repeats the call
- `# Shares acquired for +cash+ at +close+` above the formula, `# Every executed trade, newest first` above `trades.order(executed_at: :desc)`: paraphrases the method
- `# Wait for Turbo Frame to update` above `expect(page).to have_css(...)`, `# Parse environment variables` above `ENV.fetch`: labels a step

## Important Notes
- **Never silence RuboCop** with `# rubocop:disable` — an offense means the code needs changing, not the cop. Restructure until it passes cleanly (e.g. a method flagged by `Naming/PredicateMethod` for returning a boolean should stop returning one if no caller reads it). If a cop is genuinely wrong for this codebase, turn it off in `.rubocop.yml` with a rationale rather than scattering inline disables.
- **Strong Parameters** strictly enforced - never use `permit!`
- **Frozen string literals** in all files
- Prefer native Ruby over adding gems
- When making technical decisions, do not give much weight to development cost — prioritize the right long-term solution

## Rules that load with the files they cover
Claude Code loads these when it reads or edits a matching file. Read the file yourself when you plan such a change or edit through the shell:
- `.claude/rules/payments.md`: webhook ordering, subscription state, pricing
- `.claude/rules/asset-descriptions.md`: batch submit and import commands
- `.claude/rules/seo.md`: `set_seo` on every public view, sitemap, IndexNow, robots.txt
- `.claude/rules/hotwire.md`: Turbo and Stimulus: when to use which, anti-patterns, Back/Forward behavior
- `.claude/rules/css.md`: stylesheet load order, vendored core, utility classes, design tokens (never hardcode a color or size)

## Pull request media
- Visual changes show before/after screenshots on the PR: `bin/pr_media -s before.png after.png` posts them side by side as a comment on the current branch's PR (`-b` appends to the description instead, `-p N` picks another PR, `-n` only prints the markdown)
- Videos (`.mp4`, `.mov`, `.webm`) get a GIF preview through `ffmpeg` that links to the original
- Files live on the never-merged `pr-assets` branch under `pr-<n>/`; the repo is public, so never post production data or a user's details

## Agent skills

### Review checklist

Judgment rules for reviewing a diff, by area (money, Arena ledger, market data, jobs, copy): `docs/agents/review-checklist.md`. Every review, human or agent, applies it.

### Issue tracker

Issues live in Linear, team Stock Market (`STO-<n>`), through the Linear MCP. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` at the root (created lazily) plus `docs/adr/`. See `docs/agents/domain.md`.
