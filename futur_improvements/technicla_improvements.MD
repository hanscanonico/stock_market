
# Technical Debt Audit — Priority List

## Context
Full-codebase audit of the VantageLedger Rails 8 app (app code, tests, dependencies, security, infra) to produce a prioritized technical-debt list. Three areas were audited in parallel; contested findings were verified by hand. The uncommitted ability.rb guest-charts change is intentional in-flight work and is **excluded**.

**False alarms ruled out during verification:** production runs Postgres via `DATABASE_URL` (SQLite entries in `config/database.yml` are unused fallbacks); PostHog is initialized correctly (consent-gated in `app/javascript/controllers/cookie_consent_controller.js`); brakeman/rubocop/rspec all run in CI (`.github/workflows/ci.yml`).

---


## P1 — High-value, medium effort

6. **Deduplicate ~33 near-identical Stimulus chart controllers** (`app/javascript/controllers/*_chart_controller.js`, ~136 lines each ≈ 4,400 lines total). They differ only in event name, y-axis range, and reference-line config. Extract a base paned-indicator chart controller parameterized by `data-*` values or a static config; keep per-indicator files as thin subclasses. Biggest single maintenance win in the codebase. Must keep existing `js: true` system specs green (`spec/system/*_indicator_spec.rb`).
7. **DRY the criteria form partials** — `app/views/indicator_alerts/_form.html.erb` (144 lines) and `app/views/screeners/_form.html.erb` (134 lines) are ~80% identical (asset picker, indicator kind/period/output, comparator, operand toggle). Extract a shared partial.
8. **Decide and enforce CSP** (`config/initializers/content_security_policy.rb`): still `report_only = true` with `'unsafe-inline'` for styles. Review violation reports, then enforce (or document why inline styles must stay).
9. **Move Rack::Attack off `MemoryStore`** (`config/initializers/rack_attack.rb:4`) to `Rails.cache`/Redis — with multi-process Puma each worker keeps separate throttle counters.
10. **Add SimpleCov** to the test setup + CI so coverage gaps become visible (no coverage tooling exists today).

## P2 — Structural refactors (plan as dedicated tasks)

11. **Split `app/models/indicator_config.rb` (797 lines)** — 40+ indicator definitions in one struct file. Move to one config object per indicator (or YAML) behind a registry with the same lookup API.
12. **Move `app/models/concerns/symbols_names/stock_names.rb` (586 lines)** and sibling `*_names` concerns — hardcoded symbol→name hashes are data, not code. Load from YAML/JSON (or a table) at boot; keeps `Asset.all_defined_symbols` API.
13. **Slim `InvestmentSimulationsController#index`** (151 lines, 9-step private-method pipeline) into a presenter per the project's `ShowPage` pattern; same for the gating/formatting logic still inline in `app/views/assets/show.html.erb` (arrow/sign ternaries belong on `Assets::ShowPage`).
14. **Decompose `Assets::UpdateService` (127 lines)** — extract a `PythonScriptRunnerService` (subprocess spawn, timeout, stderr handling) reusable by both full and incremental sync; pairs with P0 item 2.
15. **Narrow broad `rescue StandardError`** in jobs/services (`single_asset_update_job.rb`, `daily_asset_update_job.rb`, `bulk_sync_service.rb`, `update_service.rb`, `base_importer_service.rb`, `screener_scan_service.rb`) — rescue specific errors, report to Sentry rather than only `Rails.logger`.

## P3 — Test-suite hygiene

16. **Fill spec gaps:** presenters `Arena::AgentForm`, `Arena::MyAgentsPage`, `Screeners::IndexPage` (3 of 6 presenters untested); `DatabasePrewarmJob`; model concerns (only 1 of 14 has a spec — prioritize `Assetable` and `AlertConditionValidations`).
17. **Reduce brittle waits:** 41 hardcoded `wait: 5` usages across `spec/system/*_indicator_spec.rb`; centralize via `Capybara.default_max_wait_time` and drop per-call waits.
18. **Split mega spec files** when next touched: `spec/controllers/assets_controller_spec.rb` (643 lines), `investment_simulations_controller_spec.rb` (435), `simulation_calculator_service_spec.rb` (474).

## Not debt / monitor only
- `asset_values` time-series growth: indexes are correct (`asset_id, date` unique); revisit partitioning only if row counts get very large.
- Gem health is excellent (Rails 8.1.3, Devise 5, CanCanCan 3.6, Stripe 19 — all current). No unused gems found.
- Schema: all FK columns indexed, unique constraints present, no vestigial tables (holdings recently dropped).

## Verification (when items are implemented)
- `bundle exec rspec` and `bundle exec rubocop -A` after each item; `bundle exec brakeman` after the security items (2, 4, 8).
- Item 6 (chart controllers): run the indicator `js: true` system specs to confirm pane behavior unchanged.
- Item 2: run a single-asset sync end-to-end (`SingleAssetUpdateJob` in dev console) to verify the bridge still imports values.
