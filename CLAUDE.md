# Rails Project Guide

## Commands
- Setup: `bin/setup`
- Run App: `bin/dev`
- Tests: `bundle exec rspec`
- Single spec: `bundle exec rspec spec/path/to_spec.rb:42`
- Linting: `bundle exec rubocop -A`
- Security scan: `bundle exec brakeman`

## Standards & Conventions
- **Ruby Version**: 3.3.4
- **Rails Version**: 8.0+
- **Database**: PostgreSQL
- **Views**: Hotwire (Turbo/Stimulus). Avoid custom JS unless necessary.
- **CSS**: Native CSS with utility-first design system (see CSS Architecture below)
- **Pagination**: Use `Pagy` - `@pagy, @records = pagy(scope)`

## Code Organization
- **Services** (`app/services/`): Business logic with `self.call` pattern
- **Concerns**: Model concerns in `app/models/concerns/`, service concerns in `app/services/concerns/`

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

## Authentication & Authorization
- **Devise** for authentication (with confirmable)
- **CanCanCan** for authorization
- User roles: `user` (default), `admin`
- Admin controllers inherit from `Admin::BaseController`

## Background Jobs
- **SolidQueue** (database-backed, runs inside Puma in production via `SOLID_QUEUE_IN_PUMA`)
- Jobs in `app/jobs/`
- In development, jobs run inline via `:async` adapter — no separate process needed

## Production (Fly.io)
- **App**: `vantageledger` at `https://vantage-ledger.com`
- **Deploy**: `fly deploy --app vantageledger`
- **Logs**: `fly logs --app vantageledger`
- **Console**: `fly ssh console -a vantageledger` then `bin/rails console`
- **Machines**: `app` (1GB RAM)
- **Database**: Unmanaged Fly Postgres (`vantageledger-db`), single node
- **Redis**: Upstash Redis (`vantageledger-redis`), billed per 100K commands
- **Email**: Resend via SMTP, from `noreply@vantage-ledger.com`
- **ActionCable**: Redis adapter in production
- **Credentials**: Separate per environment — `credentials.yml.enc` (dev) and `credentials/production.yml.enc` (prod), each with its own master key
- **Secrets**: `DATABASE_URL`, `REDIS_URL`, `RESEND_API_KEY`, `RAILS_MASTER_KEY`
- CSV temp files written to `Rails.root.join("tmp/")` (not root — no write permission)

## Testing Rules
- Use **RSpec** for all tests
- Use **FactoryBot** for test data
- New features need corresponding System Specs
- Use `find_each` for large dataset iteration in specs
- Shared example groups live in `spec/support/shared_examples/` (auto-loaded)
- Use factory `:stock_value` (not `:asset_value`) to create `AssetValue` records; associate via `asset:` param

## Domain Notes
- Asset data fetched via Python scripts (`venv/bin/python`)
- Asset categories: `stock`, `index`, `crypto`, `foreign_exchange`, `commodity`, `bond`, `interest_rate`
- Symbol mappings in `app/models/concerns/symbols_names/`

## Asset Architecture
- `Asset` (`app/models/asset.rb`) is an **abstract class** (`self.abstract_class = true`) — it cannot be instantiated directly and has no DB table of its own
- 7 concrete subclasses, each with its **own table**: `Stock` → `stocks`, `Crypto` → `cryptos`, `Index` → `indexes`, `ForeignExchange` → `foreign_exchanges`, `Commodity` → `commodities`, `InterestRate` → `interest_rates`, `Bond` → `bonds`
- **`schema.rb` is incomplete** — new asset tables are not reflected there; refer to `db/migrate/20260214150217_create_asset_tables.rb` for their schema
- `AssetValue` belongs to asset via a polymorphic association (`asset_type` / `asset_id`)
- Cross-table queries use `Asset.find_by_symbol` / `Asset.asset_classes` class methods (iterates all 7 tables)

## Payments (Stripe)
- **Stripe Checkout** for subscription payments (monthly)
- User model: `plan` enum (`free`/`pro`), `stripe_customer_id`, `stripe_subscription_id`, `subscription_status`
- Webhook endpoint: `POST /stripe/webhooks` → `StripeWebhooksController` (inherits `ActionController::Base`, skips CSRF, verifies Stripe signature)
- Webhook events handled: `checkout.session.completed`, `customer.subscription.updated`, `customer.subscription.deleted`, `invoice.payment_failed`
- Flow: webhook → `StripeWebhookJob` → `StripeSubscriptionHandler` service
- Pricing page: `GET /subscription/new`, Billing portal: `POST /subscription/portal`
- Local testing: run `stripe listen --forward-to localhost:3000/stripe/webhooks` in a separate terminal

## SEO
- **Helper**: `SeoHelper` (`app/helpers/seo_helper.rb`) — `set_seo(title:, description:, canonical:, noindex:)` sets meta description, canonical, OG, and Twitter Card tags; `json_ld(data)` renders JSON-LD `<script>` blocks
- **Per-page SEO**: call `set_seo` at the top of each public view; i18n keys under `seo:` in locale files
- **Layout** (`application.html.erb`): fallback meta description + Organization/WebSite JSON-LD on every page
- **Sitemap**: `GenerateSitemapJob` generates `public/sitemap.xml` from `AllAsset` — scheduled daily at 3 AM (after asset update)
- **robots.txt**: `public/robots.txt` blocks `/admin/`, `/users/`, `/subscription`, `/stripe/`, `/cable`, `/up`

## Important Notes
- **Strong Parameters** strictly enforced - never use `permit!`
- **Frozen string literals** in all files
- Prefer native Ruby over adding gems

## CSS Architecture

### File Structure (Load Order)
CSS files in `app/assets/stylesheets/` are numbered for explicit load order:

| File | Purpose |
|------|---------|
| `00-design-tokens.css` | CSS custom properties (colors, spacing, typography, shadows) |
| `01-reset.css` | Browser reset and base element styles |
| `02-forms.css` | Form elements (inputs, selects, buttons, labels) |
| `03-layout.css` | Layout utilities (containers, grid, flex, spacing) |
| `04-components.css` | Small reusable UI components (badges, alerts, spinners) |
| `05-typography.css` | Typography utilities (font sizes, weights, text transforms) |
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
Always use CSS custom properties from `00-design-tokens.css`:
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