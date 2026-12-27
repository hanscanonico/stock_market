# Review checklist

Rules a reviewer, human or agent, applies by judgment because no linter can. RuboCop, erb_lint,
i18n-tasks, database_consistency and the contract specs cover what can be checked mechanically.
Check every item that touches the diff, and report a finding only when the diff breaks the rule.

## Everywhere

- **Placement.** Writes and side effects go in a service (`app/services/`, `*Service`). Presenters
  assemble read-side data and never write. Views only display what the presenter or controller
  prepared. Value objects belong in `app/models/`.
- **Simplest Hotwire tool.** The order is HTML → CSS → Turbo Drive → Frames → Streams → Stimulus →
  custom JS. Flag any step up that the change doesn't need. Stimulus changes DOM with
  `textContent`/`classList`, never by building HTML strings.
- **Comments.** Each comment states something the code can't: a constraint, a coupling, a deliberate
  oddity, or a domain fact. Flag every added comment that restates the line below it, labels a
  section or step, paraphrases a method or class name, narrates, or talks to the reviewer, even a
  one-liner (examples in CLAUDE.md, Comments). The length checks only limit size.
- **Siblings.** A fix names the other places that hold the same rule: the other callers, lists, pages,
  jobs, emails, both languages. Search for them, then fix them in the same PR or say why they are right.
  Prefer moving the rule to one place over fixing each copy.
- **Specs fail when the code is wrong.** Run `bin/break_lines` on a diff that changes conditions or
  calculations. For each break it lists, add an example or say why the break changes nothing. Look also
  for records created in the order the page shows them, and limits tried on either side but never on the
  exact value.
- **Specs test behaviour.** A new feature has a system spec that reaches the new UI. A negative
  assertion (`have_no_*`) must run after the page has rendered what it waits for, or it passes
  vacuously. Doubles must point at real classes.
- **Copy.** New user-facing text exists in both `en` and `fr`, and the French reads as written by a
  French speaker, not as a word-for-word translation. Copy never names Yahoo.
- **Text that the change makes untrue.** When a change alters what the app does (a limit, a plan, a
  default, how fresh a price is, how an alert arrives), search the locales, `config/articles.yml` and its
  texts, the emails, `llms.txt` and the pricing page for sentences about the old behaviour.
- **Figures.** The sign, arrow and colour of a change come from the figure as shown, after rounding:
  `change_direction`, `change_arrow` and `signed_change` do it. A new way to write a price, a percentage or
  a change needs a reason not to use the shared helper. Check each at zero, at -0.004 and on a French page.
- **Small screens.** New rows, tables and headings fit 320 px in French with long values (`BTC-USD` over
  100,000, `^GSPC`), not only with AAPL.
- **Cached results.** If a change makes a block given to `cache_read`, `cached` or
  `cache_until_stock_sync` return a different value for the same key (a figure, a colour, a dataset
  option), it also moves the key: bump `CachedRead::CACHE_VERSION` or rename the block's namespace.
  Otherwise pages keep the old value until the next sync, for up to 25 hours, and no spec sees it.
  The key of the indicators' charts moves alone when one of `Indicators::ChartDatasetsService::FILES`
  changes. A change elsewhere that alters them (their bars, warmup or currency conversion) still needs
  the bump, as do the other cached figures that a calculator works out.
  Adding, removing or renaming a member of a cached `Data` needs neither: an entry stored with the old
  members is read as a miss.
- **Decisions.** If a change contradicts an ADR in `docs/adr/`, either the ADR is amended in the
  same PR or the change is wrong. A lasting architectural choice gets a new ADR.

## Money and entitlement: `Billing::`, `StripeWebhook*`, `User#plan`

Read `docs/adr/0004-stripe-webhook-ordering.md` first.

- Every handler is safe to run twice, and safe to run out of order. The `StripeEvent.claim` runs
  inside the transaction that applies the event.
- Subscription events resolve the user through `stripe_subscription_id`, never through
  `stripe_customer_id`, and a blank id matches nobody.
- An event strictly older than the user's `stripe_event_at` watermark changes nothing.
- Only infrastructure errors retry. An application error stays visible in failed executions
  instead of being retried or rescued into silence.

## Arena ledger: `Arena::` rounds, positions, trades, snapshots

Read `docs/adr/0003-arena-execution-settlement.md` first.

- A position close and the trade that books its cash happen in one transaction under the round's
  lock. Nothing that moves cash runs outside it.
- A retried job or a rerun for the same (round, date) must not book anything twice.
- Cash and quantities never drift through float rounding: check the column types and the
  arithmetic.

## Market data: `Assets::SyncService`, `PriceSources::`, `config/symbols/`

Read `docs/adr/0009-stored-bars-follow-the-source.md` and `docs/adr/0010-fetch-yahoo-prices-from-ruby.md` first.

- An empty frame from the source is a failure to report, never a success with zero bars.
- Stored bars follow the source. A change never "repairs" history locally.
- A symbol the source stops quoting moves to its successor through `config/symbols/successors.yml`
  and a data migration.
- Code that reads "the latest price" says which one it accepts. An asset that stopped trading keeps its
  last bar, so a ranking, an alert or a total checks `recently_priced?` or the date of the session.
- Assets close at different times: a coin trades on Sunday, Paris closes before New York, December 24 is
  short. Code that compares or adds assets takes each one's own session, and has an example with a share
  and a coin over a weekend.
- "This year", "this month" and "finished" are tried on January 1, before the year's first close and
  before the last close of the old one is stored.

## Jobs and schedules

- The lane fits the work (CLAUDE.md, Background Jobs). Money and time-sensitive work goes on
  `critical`, user email on `notifications`, Yahoo I/O on `imports`.
- A job that runs daily over the same bars doesn't send the same alert or email again on the next
  run.

## Funnel and paywall

- Events go through `Funnel::TrackService` and its consent gate (`docs/adr/0008-funnel-events.md`).
- Links to the pricing page use `paywall_link_to`.
