# 0045 — What followed a move is set beside what followed any day, one case per episode

- Status: Accepted
- Date: 2026-12-31

## Context

People ask whether a stock usually bounces back after a big fall, a death cross or an RSI under 30. Quoting past
cases alone misleads: a stock that rose over time was higher a month after most days, whatever happened on them. The
same calculation already existed for fixed assets on several pages (crosses, the RSI guide, decision days).

## Decision

- **One page, `/what-happened-next/:symbol/:event`, free and without an account.** `MarketEvents::HitsService` finds
  the closes where an event of `MarketEvent::ALL` happened; `MarketEvents::AnswerService` keeps the cases, measures
  what followed a week, a month, three months and a year later, in sessions of the asset's market, and does the same
  for every close from the first one that could have been a case. Each answer is cached until the asset's next sync.
- **One case per episode.** A close counts as a new case only a month after the last case. A fall of 10% in a week
  holds on several days in a row, and counting each would weigh one crash many times. Golden and death crosses are
  the exception: each cross counts, as on `/golden-death-crosses`, whose detection and figures the page shares
  through `AverageGaps` and `EventOutcome`; at the horizons both pages show, 3 months and a year, the figures agree.
- **Under 20 cases, no share and no verdict**, only the list. A horizon with fewer than 20 known changes shows none.
- **Chance is tested against random groups of ordinary days.** 1,000 groups of as many ordinary days, drawn with a
  seed taken from the asset and the event, give 1,000 medians. The share of them at least as far out as the cases',
  on the same side, is shown; 2.5% or less is called rare, never proof, as in ADR 0028. The page says once that one
  question in twenty looks special by luck.
- **Only a chosen set is indexed** (`config/market_events.yml`) and listed in the sitemap. Every other combination
  is noindex, so the thousands of pages a bot can reach don't dilute the site.
- **The index sets the chosen questions side by side:** how often each asset was higher a month after each
  move, against any day, under the same rule of 20 cases. The figures take many seconds to work out:
  `MarketStatisticsPrewarmJob` does soon after each sync, and the page only reads what `MarketEvents::MonthLaterService`
  kept. A figure that is not kept yet is a plain link.
- **The alert button fills in the closest alert:** the ready alert of the same condition, the rate of change over a
  week for weekly moves, a price alert at the level a daily move or a new year high or low would reach. Closes in a
  row have no alert.

## Consequences

- Companies that disappeared are mostly missing, which flatters what followed a fall: the page says so.
- Episodes that follow each other closely overlap at the longer horizons, and so do random days: the test compares
  like with like, but a share near the limit can move to the other side with a few more closes.
- `Articles::RsiSignalsService`, `CrossOutcomes` and `Assets::EventDaysService` keep their own counting, which their
  pages describe (every signal, other horizons, averages rather than medians).
