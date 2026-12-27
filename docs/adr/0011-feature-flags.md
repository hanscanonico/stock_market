# 0011 — Feature flags with Flipper

- Status: Accepted
- Date: 2026-11-08
- 2026-11-21: the rollout this was built for ended and STO-99 removed its feature, `yahoo_ruby_client`,
  from the code. Flipper stays, with no feature in use.
- 2026-12-04: `arena_backtests` (STO-103) gated backtests from 2026-12-02 until it was on for everyone,
  then left the code. Flipper stays, with no feature in use.
- 2026-12-27: `live_quotes` (ADR 0026), the switch for current prices since 2026-12-23, left the code. Flipper
  stays, with no feature in use.

## Context

The Ruby Yahoo client (ADR 0010) goes live for a share of assets first, and that share grows only as the
nightly runs stay clean. A deploy changes the whole app at once. A flag changes a share in seconds,
without a deploy, and turns a bad rollout off.

## Decision

- **Flipper 1.4**, with its ActiveRecord adapter: `flipper_features` and `flipper_gates` in the primary
  database. The owner chose it over a table of our own for its other gates (on or off, named actors,
  groups, a percentage of time) and its ready-made UI. PostHog's flags were not an option: the nightly
  import must not depend on an analytics service.
- **Changed at `/admin/flipper`**, Flipper's UI, linked from the admin tabs. Devise's `authenticate`
  route lets only admins in: anyone else signed in gets a 404, a signed-out visitor the sign-in page.
  The UI shows no way to create a feature, since code adds the ones it reads by migration (a gate change
  posted for an unknown name still adds it), and it asks for the feature's name before enabling one for
  everyone.
- **A percentage of actors** covers a stable share of keys, such as asset symbols: a key is in while the
  CRC32 of the feature's name and the key falls below the percentage. The same keys stay in across
  processes and deploys, and raising the percentage keeps every key it already covered.
- **Nothing leaves the app.** Flipper Cloud and its telemetry load only with a `FLIPPER_CLOUD_TOKEN`,
  which we don't set, and the UI's version check, a browser fetch to flippercloud.io, is off. The UI's
  unlinked settings, which import or export every flag and whose "Migrate to Flipper Cloud" button posts
  them all to flippercloud.io without any token, answer 404: the route leaves out `/admin/flipper/settings`.
- **Requests don't preload flags**, since only jobs read them. Specs run on a memory
  adapter, emptied before each example.
- **Every feature is on in specs** until an example calls `Flipper.disable` (since 2026-12-27). They were off
  before: specs that didn't enable `live_quotes` went on testing pages without it after production had it, and only the removal
  of the flag showed it. The pull request that adds a flag tests both states, and a spec refuses a flag that no
  example switches off.

## Consequences

- Each check in a job is a query: Flipper memoizes only within a request.
- A feature no code reads any more should go, from the UI's danger zone or a migration, so the list
  shows only live switches.
- The UI is Flipper's own: English, Bootstrap, outside the design system.
