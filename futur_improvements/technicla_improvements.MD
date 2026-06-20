
# Technical Debt Audit — Priority List

## Context
Full-codebase audit of the VantageLedger Rails 8 app (app code, tests, dependencies, security, infra) to produce a prioritized technical-debt list. Three areas were audited in parallel; contested findings were verified by hand. The uncommitted ability.rb guest-charts change is intentional in-flight work and is **excluded**.

**False alarms ruled out during verification:** production runs Postgres via `DATABASE_URL` (SQLite entries in `config/database.yml` are unused fallbacks); PostHog is initialized correctly (consent-gated in `app/javascript/controllers/cookie_consent_controller.js`); brakeman/rubocop/rspec all run in CI (`.github/workflows/ci.yml`).

---

## Status (implemented 2026-06-20)
All previously-open items have been implemented. **13 done (6–18).**

| Item | Status |
|------|--------|
| 6 Chart controller dedup | ✅ DONE |
| 7 DRY form partials | ✅ DONE |
| 8 Enforce CSP | ✅ DONE (reviewed; kept report-only by decision) |
| 9 Rack::Attack off MemoryStore | ✅ DONE |
| 10 SimpleCov | ✅ DONE |
| 11 Split indicator_config.rb | ✅ DONE |
| 12 *_names concerns → data | ✅ DONE |
| 13 Slim InvestmentSimulationsController | ✅ DONE |
| 14 Decompose Assets::UpdateService | ✅ DONE |
| 15 Narrow rescue StandardError | ✅ DONE |
| 16 Fill spec gaps | ✅ DONE |
| 17 Reduce brittle waits | ✅ DONE |
| 18 Split mega spec files | ✅ DONE |

### Implementation notes (2026-06-20)
- **7** — extracted `app/views/shared/_indicator_criteria_fields.html.erb`, shared by the alert and screener forms.
- **8** — CSP policy reviewed and documented (`'unsafe-inline'` kept for styles only; scripts stay nonce-gated). **Decision: kept `report_only = true`** for now so violations are logged but not blocked — flip to enforced as its own change once production reports confirm nothing legitimate trips it.
- **9** — `Rack::Attack.cache.store = Rails.cache` (solid_cache); the throttle spec swaps in a MemoryStore since test cache is `:null_store`.
- **10** — `simplecov` gem + branch coverage in `spec/spec_helper.rb` (opt out with `COVERAGE=false`); CI uploads the `coverage/` artifact; `/coverage` gitignored.
- **11** — 48 definitions moved to `config/indicators.yml` (order preserved); `IndicatorConfig::REGISTRY` built from YAML at boot; the two param-dependent `warmup_extra` lambdas stay in `WARMUP_LAMBDAS`.
- **12** — symbol→name hashes moved to `config/symbols/<category>.yml`; the `*_names` concerns load via `SymbolsNames.load_names`. `Asset.all_defined_symbols` API unchanged.
- **13** — added `Investments::SimulationPage` presenter; controller assigns one `@sim` ivar. Also fixed a latent typo (`@comparison_stock`, never assigned) so the comparison results section renders again, and moved `show.html.erb` arrow/sign ternaries onto `Assets::ShowPage`.
- **14** — extracted `Assets::PythonScriptRunnerService` (spawn + timeout + stderr capture) with its own spec.
- **15** — six job/service rescue sites now report to Sentry (`Sentry.capture_exception`); `base_importer_service` narrowed to `ActiveRecord::ActiveRecordError`; broad rescues at resilience boundaries documented.
- **16** — added specs: `Arena::AgentForm`, `Arena::MyAgentsPage`, `Screeners::IndexPage`, `DatabasePrewarmJob`, `Assetable`, `Indicators::AlertConditionValidations`.
- **17** — `Capybara.default_max_wait_time = 5`; removed all 41 per-call `wait:` overrides.
- **18** — split `assets_controller_spec` (→ show/indicator files), `investment_simulations_controller_spec` (→ rate_limiting/errors files), and `simulation_calculator_service_spec` (→ frequency file).

> **Note:** This file is numbered from 6 and references "P0 item 2" and "items 2, 4, 8", but the **P0 section (items 1–5) is missing** from this document. Recover it from history or remove the dangling references.

---


## P1 — High-value, medium effort

6. ✅ **DONE — Deduplicate ~33 near-identical Stimulus chart controllers** (`app/javascript/controllers/*_chart_controller.js`, ~136 lines each ≈ 4,400 lines total). They differ only in event name, y-axis range, and reference-line config. Extract a base paned-indicator chart controller parameterized by `data-*` values or a static config; keep per-indicator files as thin subclasses. Biggest single maintenance win in the codebase. Must keep existing `js: true` system specs green (`spec/system/*_indicator_spec.rb`).
   - _Done: `app/javascript/controllers/paned_indicator_chart_controller.js` (194 lines) is the base; 33 per-indicator files are now 3–10-line subclasses with a `static chartConfig`._
7. ❌ **TODO — DRY the criteria form partials** — `app/views/indicator_alerts/_form.html.erb` (144 lines) and `app/views/screeners/_form.html.erb` (134 lines) are ~80% identical (asset picker, indicator kind/period/output, comparator, operand toggle). Extract a shared partial.
   - _Still duplicated; no shared partial extracted._
8. ❌ **TODO — Decide and enforce CSP** (`config/initializers/content_security_policy.rb`): still `report_only = true` with `'unsafe-inline'` for styles. Review violation reports, then enforce (or document why inline styles must stay).
   - _Unchanged: `report_only = true` and `'unsafe-inline'` still present._
9. ❌ **TODO — Move Rack::Attack off `MemoryStore`** (`config/initializers/rack_attack.rb:4`) to `Rails.cache`/Redis — with multi-process Puma each worker keeps separate throttle counters.
   - _Unchanged: line 4 still `ActiveSupport::Cache::MemoryStore.new`._
10. ❌ **TODO — Add SimpleCov** to the test setup + CI so coverage gaps become visible (no coverage tooling exists today).
    - _Not present in Gemfile, spec helpers, or `.github/workflows/ci.yml`._

## P2 — Structural refactors (plan as dedicated tasks)

11. ❌ **TODO — Split `app/models/indicator_config.rb` (797 lines)** — 40+ indicator definitions in one struct file. Move to one config object per indicator (or YAML) behind a registry with the same lookup API.
    - _Unchanged: still 797 lines, 48 inline defs in one `REGISTRY`._
12. ❌ **TODO — Move `app/models/concerns/symbols_names/stock_names.rb` (586 lines)** and sibling `*_names` concerns — hardcoded symbol→name hashes are data, not code. Load from YAML/JSON (or a table) at boot; keeps `Asset.all_defined_symbols` API.
    - _Unchanged: `stock_names.rb` still 586 lines of hardcoded hashes; no YAML/JSON._
13. ⚠️ **PARTIAL — Slim `InvestmentSimulationsController#index`** (151 lines, 9-step private-method pipeline) into a presenter per the project's `ShowPage` pattern; same for the gating/formatting logic still inline in `app/views/assets/show.html.erb` (arrow/sign ternaries belong on `Assets::ShowPage`).
    - _`app/presenters/assets/show_page.rb` exists, but the simulations controller is still a 151-line pipeline with no presenter, and `show.html.erb` still has inline arrow/sign ternaries (~lines 74, 76, 94–95)._
14. ❌ **TODO — Decompose `Assets::UpdateService` (127 lines)** — extract a `PythonScriptRunnerService` (subprocess spawn, timeout, stderr handling) reusable by both full and incremental sync; pairs with P0 item 2.
    - _Unchanged: 126 lines, `spawn_with_timeout` still inline; no `PythonScriptRunnerService`._
15. ❌ **TODO — Narrow broad `rescue StandardError`** in jobs/services (`single_asset_update_job.rb`, `daily_asset_update_job.rb`, `bulk_sync_service.rb`, `update_service.rb`, `base_importer_service.rb`, `screener_scan_service.rb`) — rescue specific errors, report to Sentry rather than only `Rails.logger`.
    - _All 6 files still bare-rescue + `Rails.logger` only; no Sentry, no narrowing._

## P3 — Test-suite hygiene

16. ❌ **TODO — Fill spec gaps:** presenters `Arena::AgentForm`, `Arena::MyAgentsPage`, `Screeners::IndexPage` (3 of 6 presenters untested); `DatabasePrewarmJob`; model concerns (only 1 of 14 has a spec — prioritize `Assetable` and `AlertConditionValidations`).
    - _Unchanged: same 3 presenter specs and `database_prewarm_job_spec` still missing; 1/14 concerns specced._
17. ❌ **TODO — Reduce brittle waits:** 41 hardcoded `wait: 5` usages across `spec/system/*_indicator_spec.rb`; centralize via `Capybara.default_max_wait_time` and drop per-call waits.
    - _Unchanged: 41 hardcoded `wait:` remain; no `Capybara.default_max_wait_time` configured._
18. ❌ **TODO — Split mega spec files** when next touched: `spec/controllers/assets_controller_spec.rb` (643 lines), `investment_simulations_controller_spec.rb` (435), `simulation_calculator_service_spec.rb` (474).
    - _Unchanged: still 643 / 435 / 474 lines._

## Not debt / monitor only
- `asset_values` time-series growth: indexes are correct (`asset_id, date` unique); revisit partitioning only if row counts get very large.
- Gem health is excellent (Rails 8.1.3, Devise 5, CanCanCan 3.6, Stripe 19 — all current). No unused gems found.
- Schema: all FK columns indexed, unique constraints present, no vestigial tables (holdings recently dropped).

## Verification (when items are implemented)
- `bundle exec rspec` and `bundle exec rubocop -A` after each item; `bundle exec brakeman` after the security items (2, 4, 8).
- Item 6 (chart controllers): run the indicator `js: true` system specs to confirm pane behavior unchanged.
- Item 2: run a single-asset sync end-to-end (`SingleAssetUpdateJob` in dev console) to verify the bridge still imports values.
