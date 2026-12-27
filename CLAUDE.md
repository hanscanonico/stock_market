# Rails Project Guide

## Commands
- Setup: `bin/setup`
- Run App: `bin/dev`
- Tests: `bundle exec rspec` (or `bin/rspec` — bare `rspec` activates the wrong json gem and fails to boot)
- Single spec: `bundle exec rspec spec/path/to_spec.rb:42`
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
- **Stack**: `docker-compose.yml` at repo root — `app` (existing Dockerfile, Puma on 8080 with `SOLID_QUEUE_IN_PUMA=1`), `db` (postgres:17, four databases: primary + `_cache`/`_queue`/`_cable`, created by `deploy/initdb/create_databases.sql`), `cloudflared`
- **Deploy**: automatic — the CI `deploy` job runs `bin/deploy` on the mini PC after every green push to master, through a self-hosted GitHub Actions runner (`~/actions-runner`, label `vantage-prod`, systemd service `actions.runner.hanscanonico-stock_market.mini-pc`, installed with `bin/setup_runner`). `bin/deploy` does git fetch (authenticated with the job token via `GITHUB_TOKEN`, since the host's `gh` credential lives in a keyring that is locked without a desktop session) + fast-forward to `DEPLOY_REF`, build, `db:migrate db:setup_solid`, restart, health-check `/up`; run it by hand on the host as a manual fallback
- **Logs**: `docker compose logs -f app`
- **Console**: `docker compose exec app bin/rails console`
- **Read-only SQL** (from a dev machine): `bin/prod_sql "SELECT ..."`, `-d queue|cache|cable` for the Solid* databases, or SQL on stdin. Runs as the `read_only` role (`pg_read_all_data`, read-only transactions, 30s statement timeout), so it cannot write
- **Secrets**: in the gitignored `.env` (see `.env.example`) — `POSTGRES_PASSWORD`, `RAILS_MASTER_KEY`, `RESEND_API_KEY`, `CLOUDFLARE_TUNNEL_TOKEN`, optional `SENTRY_DSN`/`POSTHOG_*`. No Redis anywhere — cache/queue/cable are all Solid* on Postgres
- **Backups**: `bin/backup_db` nightly (systemd timer) → `~/backups/`, 14-day rotation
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
- Symbol data lives in `config/symbols/<category>.yml`, loaded at boot via the thin loader modules in `app/models/concerns/symbols_names/` (e.g. `SymbolsNames::StockNames`). An optional `name_fr` is the name shown on French pages: display `asset.processed_name`, never `asset.name`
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

## Payments (Stripe)
- **Stripe Checkout** for subscription payments (monthly)
- User model: `plan` enum (`free`/`pro`), `stripe_customer_id`, `stripe_subscription_id`, `subscription_status`, `stripe_event_at`
- Webhook endpoint: `POST /stripe/webhooks` → `StripeWebhooksController` (inherits `ActionController::Base`, skips CSRF, verifies Stripe signature)
- Webhook events handled: `checkout.session.completed`, `customer.subscription.updated`, `customer.subscription.deleted`, `invoice.payment_failed`
- Flow: webhook → `StripeWebhookJob` (lane `critical`) → `Billing::SubscriptionHandlerService`
- Deliveries are at-least-once and unordered. The `stripe_events` inbox ledger collapses redeliveries, the per-user `stripe_event_at` watermark refuses events older than the newest applied one, and subscription events resolve their user through `stripe_subscription_id` — never `stripe_customer_id`, which is deliberately retained past cancellation. Read `docs/adr/0004-stripe-webhook-ordering.md` before touching a handler in `Billing::SubscriptionHandlerService`
- Pricing page: `GET /pricing` (public; `new_subscription_path`), Billing portal: `POST /subscription/portal`
- Launch price: Pro sells at `ProPrice::CURRENT`, the regular Stripe price less the coupon `launch-price` (€4 off, forever). The coupon must exist in each Stripe mode, or checkout fails. Once it is dropped from checkout, subscribers who have it keep it
- Local testing: run `stripe listen --forward-to localhost:3000/stripe/webhooks` in a separate terminal

## AI Asset Descriptions
- `AssetDescription`: one AI-written summary per asset and locale, shown as the asset page "About" section and SEO description; unrelated to `assets.description`
- `bin/rails asset_descriptions:submit` (`CATEGORY=`, `LOCALES=`, `LIMIT=`, `ALL=1`) → Message Batches API; `asset_descriptions:import` (rerunnable) stores ended batches; `asset_descriptions:status`
- Needs `ANTHROPIC_API_KEY` in `.env`; specs inject a stubbed `client:` and never hit the API

## Funnel analytics
- Funnel events go through `Funnel::TrackService`, never straight to PostHog: it holds the list of events and the consent gate. Read `docs/adr/0008-funnel-events.md` before adding one
- Link to the pricing page with `paywall_link_to`; a plain `link_to` loses paywall views to Turbo's hover prefetch

## SEO
- **Helper**: `SeoHelper` (`app/helpers/seo_helper.rb`) — `set_seo(title:, description:, canonical:, noindex:)` sets meta description, canonical, OG, and Twitter Card tags; `json_ld(data)` renders JSON-LD `<script>` blocks
- **Per-page SEO**: call `set_seo` at the top of each public view; i18n keys under `seo:` in locale files
- **Layout** (`application.html.erb`): fallback meta description + Organization/WebSite JSON-LD on every page
- **Sitemap**: `GET /sitemap.xml` → `SitemapsController` → `Sitemaps::DocumentService`, built on a cache miss and held in `Rails.cache` for a day. `lastmod` is only ever a real change date (newest price bar, Arena snapshot, article `updated_on`) and is omitted where none exists. Never write it under `public/`: deploys replace the container, and a file there would shadow the route
- **IndexNow**: `SearchEngines::AnnouncePagesJob` tells Bing and others each day about sitemap pages that are new, removed or, for `monthly`/`yearly` ones, changed. `announced_pages` remembers what was sent
- **robots.txt**: `config/robots.txt`, served by `RobotsTxtController` with a one-hour cache (Cloudflare keeps files under `public/` for a year), blocks `/admin/`, `/users/`, `/subscription`, `/stripe/`, `/cable`, `/up`

## Hotwire Architecture

### Decision Hierarchy
Always prefer the simplest tool that solves the problem:

**HTML → CSS → Turbo Drive → Turbo Frames → Turbo Streams → Stimulus → Custom JS**

Never jump to a complex solution when a simpler one works.

### Turbo Drive
- Automatically converts link clicks and form submissions into AJAX requests — zero config needed
- Provides SPA-like speed for free; rely on it by default

### Turbo Frames
Use for **isolated, self-contained** page regions:
- Inline edit forms, comment forms, modal triggers
- Lazy loading sections: `<turbo-frame id="..." loading="lazy" src="...">`
- Each frame should map to its own resourceful controller action
- Frames degrade gracefully (full page load without JS)

```erb
<%# Lazy-loaded frame %>
<turbo-frame id="stats" loading="lazy" src="<%= stats_path %>">
  <p>Loading...</p>
</turbo-frame>
```

### Turbo Streams
Use when **multiple page regions** need simultaneous updates, or for **real-time** via ActionCable:

```ruby
# HTTP response (after form submit)
respond_to do |format|
  format.turbo_stream
  format.html { redirect_to @record }
end
```

```erb
<%# app/views/records/create.turbo_stream.erb %>
<%= turbo_stream.append "records", @record %>
<%= turbo_stream.replace "flash", partial: "shared/flash" %>
```

**ActionCable broadcasts** (real-time, multi-user):
```ruby
# Model
after_create_commit -> { broadcast_append_to "feed" }

# Or with Turbo 8 morphing
broadcasts_refreshes
```

```erb
<%# View %>
<%= turbo_stream_from "feed" %>
```

### Turbo 8 Morphing (Rails 8+)
- `broadcasts_refreshes` on model triggers automatic morph on create/update/destroy
- Use `data-turbo-permanent` on elements that should not be re-rendered (dropdowns, open forms)
- After morphing, Stimulus controllers may lose state — reconnect with `data-action="turbo:morph@window->controller#connect"`
- Not ideal for search filters, query-param-driven pages, or infinite scroll — use Frames/Streams there

### Stimulus
Use Stimulus only for **client-side behavior** that doesn't need a server round-trip:
- Integrating third-party JS libraries (datepickers, charts, tooltips)
- Small DOM interactions: character counters, toggling classes, clipboard copy
- Wiring Turbo components together (triggering a frame refresh on a timer or input event)
- Use lifecycle callbacks (`connect`, `disconnect`, `targetConnected`) to initialize/teardown libs
- On Back and Forward, Turbo shows a copy of the page as it was left and runs `connect()` on it. A controller that changes the page (text, `hidden`, `open`, a library's markup) sets it right in `connect()`, and keeps the choices the visitor made in its fields. A frame that advances the history copies the page before `turbo:before-cache`, so that event is too late. Cover it with `page.go_back` in the system spec

**Stimulus controllers must stay small and focused** — one responsibility per controller.

```js
// Good: focused, reusable
export default class extends Controller {
  static targets = ["count"]
  update() { this.countTarget.textContent = this.inputTarget.value.length }
}
```

### Anti-Patterns to Avoid

| Anti-Pattern | Why Bad | Do Instead |
|---|---|---|
| **Turbo Stream soup** | Many streams in one response → race conditions, hard to maintain | Use a single `redirect_to` + morph refresh, or one Turbo Frame |
| **Stimulus for templating** | Building HTML strings in JS breaks server-rendering model | Use Turbo Frames with a real controller action |
| **innerHTML in Stimulus** | Bypasses Turbo's DOM management, causes bugs with reconnection | Use `textContent`, `classList`, or `insertAdjacentHTML` carefully |
| **Client-side validation only** | Server validation is always required anyway | Add a Turbo Frame round-trip for validation feedback |
| **Hall-monitor Stimulus controllers** | God controllers watching the whole page break reusability | Keep controllers scoped to their element |
| **Skipping Turbo Drive for SPA feel** | Turbo Drive already gives you that for free | Let it work; only opt-out with `data-turbo="false"` when needed |

### Combining Tools
Complex features often combine tools:
- **Search/filter**: form submits via Turbo Frame (`data-turbo-frame="results"`) — no Stimulus needed
- **Modals**: Turbo Frame as overlay + Stimulus to close on backdrop click
- **Live notifications**: ActionCable broadcast → `turbo_stream.append` to notification list
- **Inline edit**: Turbo Frame wrapping both display and form views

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

## CSS Architecture

### File Structure (Load Order)
CSS files in `app/assets/stylesheets/` are numbered for explicit load order.
Production serves them joined in that order (`lib/tasks/stylesheets.rake`), so each file must be complete on its own and `@import` can't be used.
The numbered core (`00`–`05`) is the shared design system, **vendored from
`~/Projets/rails_template`** — improve it here, then port the change back to
that repo (and vice versa). App-specific styles are never vendored.

| File | Purpose |
|------|---------|
| `00-tokens-brand.css` | Brand layer: colors, font stacks, wordmark — swap this file to rebrand |
| `00-tokens-structural.css` | Structural layer: type scale, spacing, radii, shadows, motion, component tokens |
| `01-buttons.css` | Button styles (base reset lives in `application.css`) |
| `02-forms.css` | Form elements (inputs, selects, buttons, labels) |
| `03-layout.css` | Layout utilities (containers, grid, flex, spacing) |
| `04-components.css` | Small reusable UI components (badges, alerts, spinners) |
| `05-typography.css` | Typography utilities (font sizes, weights, text transforms) |
| `app-tokens.css` | App-specific tokens: category colors, indicator pane height (not vendored). Indicator line and dot colours are chart data and live in `config/indicators.yml` |
| `tom-select.min.css` | Upstream Tom Select stylesheet, self-hosted instead of CDN-loaded — never edit; restyle via `tom-select-overrides.css` |
| `*.css` | Component-specific styles (navbar, assets, admin, etc.) |

### Utility Classes

**Layout (`03-layout.css`)**
- Containers: `.container`, `.container-narrow`, `.container-wide`
- Grid: `.grid`, `.grid-2`, `.grid-3`, `.grid-4`, `.grid-auto`
- Flex: `.flex`, `.flex-center`, `.flex-between`, `.flex-wrap`, `.flex-col`, `.inline-flex`
- Gap: `.gap-1` through `.gap-8`
- Spacing: `.m-0`–`.m-8`, `.mt-*`, `.mb-*`, `.ml-*`, `.mr-*`, `.mx-*`, `.my-*` (same for padding with `.p-*`)
- Display: `.hidden`, `.block`, `.inline-block`, `.hidden-mobile`, `.hidden-desktop`
- Text alignment: `.text-left`, `.text-center`, `.text-right`

**Typography (`05-typography.css`)**
- Sizes: `.text-xs`, `.text-sm`, `.text-base`, `.text-lg`, `.text-xl`, `.text-2xl`, `.text-3xl`, `.text-4xl`
- Weights: `.font-normal`, `.font-medium`, `.font-semibold`, `.font-bold`
- Line heights: `.leading-tight`, `.leading-normal`, `.leading-relaxed`
- Transforms: `.uppercase`, `.lowercase`, `.capitalize`, `.normal-case`
- Spacing: `.tracking-tight`, `.tracking-normal`, `.tracking-wide`
- Truncation: `.truncate`, `.line-clamp-2`, `.line-clamp-3`
- Colors: `.text-primary`, `.text-secondary`, `.text-muted`, `.text-success`, `.text-error`, `.text-warning`

**Components (`04-components.css`)**
- Card: `.card`
- Badges: `.badge`, `.badge-success`, `.badge-warning`, `.badge-error`, `.badge-info`
- Alerts: `.alert`, `.alert-success`, `.alert-warning`, `.alert-error`, `.alert-info`
- Dividers: `.divider`, `.divider-vertical`
- Code: `.code`, `.code-block`
- Loading: `.spinner`, `.progress-bar`
- Tooltips: `.tooltip`

### When to Use What

**Use utility classes for:**
- Common layout patterns (flex, grid, spacing)
- Typography adjustments
- Simple visual states (badges, alerts)
- One-off styling that doesn't warrant a component

**Keep component CSS for:**
- Complex, multi-element components (cards, tables, forms)
- Components with hover/focus/active states
- Responsive behavior specific to a component
- Domain-specific styling (stock charts, admin tables)

### Design Tokens
Always use CSS custom properties from the token files (`00-tokens-brand.css`, `00-tokens-structural.css`, `app-tokens.css`):
```css
/* Good */
color: var(--color-text-primary);
padding: var(--space-4);
border-radius: var(--radius-default);

/* Bad */
color: #333;
padding: 16px;
border-radius: 8px;
```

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
