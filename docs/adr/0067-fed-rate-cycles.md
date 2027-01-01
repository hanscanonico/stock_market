# 0067 — Fed rate cycles: every change since 1994 in FedMeetings, each turn from the close of its decision day

- Status: Accepted
- Date: 2027-01-01

## Context

`/fed-rate-cycles` answers what the S&P 500 did once the Fed started raising rates, or cutting them. Published answers
each count their own way (where the clock starts, which hikes count), and stop on the day they were written.
`FedMeetings::ALL` held every meeting since 2015 for `/fed-decision-days`, which says "since 2015" and must not move.

## Decision

- **Every change since 1994 is in `FedMeetings`**, from the Fed's lists of changes (`openmarket.htm` from 2003,
  `openmarket_archive.htm` from 1990 to 2002), read on 2027-01-01. `CHANGES_BEFORE_2015` holds the changes only, not
  the meetings that changed nothing: one target until December 16, 2008, then the top of the range. `ALL` is
  unchanged and `/fed-decision-days` reads only it, so its text is the same letter for letter but for a link here.
  `UPPER_BEFORE_2015` is now the last change before 2015 rather than a figure of its own.
- **Dates are those of the decision.** The Fed's list dates each change since 2015 by the day it took effect, the one
  after the statement (December 17, 2015 for the decision of the 16th; March 4, 2020 for the statement of March 3).
  Before 2008 its dates are those of the announcement, between meetings too (April 18, 1994; October 15, 1998;
  January 3, April 18 and September 17, 2001; January 22 and October 8, 2008).
- **A turn is a change that goes the other way from the change before** (`FedMeetings.turns`): the first rise after
  cuts, the first cut after rises, however many follow, so March 1997, a lone rise, counts. The list starts with the
  cut of September 4, 1992, dated the day it took effect, only so that February 4, 1994 is a turn: before 1994 the Fed
  announced nothing on the day, so no earlier turn is measured. Since 1994: 7 first rises and 6 first cuts.
- **The clock starts at the close of the day of the decision**, the first close once it was known, or the next
  session's when New York was shut. ADR 0063's events start at the close before the news because they came
  unannounced; each page says its own rule.
- **The figures** (`FedRateCycles::TurnsService`): the change after 21, 63, 126, 252 and 504 sessions, and the line
  up to 504. Any day is every close from the first turn's, February 4, 1994, over the same horizons. A period not over
  yet is blank and out of the counts.
- **Chance below ADR 0045's 20 cases.** `BesideAnyDay`, shared with ADR 0063, draws 1,000 random groups of as many
  ordinary days from 5 turns up, so that the page can say how often luck goes as far. It says with it that so few
  turns prove nothing, and gives no forecast.
- **The opening is written from the data**: the latest turn at the longest horizon it reached, how many turns of its
  kind were on the same side then, how often any day was, then a year later (or two once a year has passed), then
  chance at the first horizon. It stays true as closes come, when the next turn comes and when the latest turn
  reaches six months.
- **A new decision needs no code of this page.** After each meeting a person still enters its rate in
  `FedMeetings::UPPER_BOUNDS`, as `/fed-decision-days` already needs; the page says which decisions already taken
  are not entered yet. A rise or cut against the last change becomes the latest turn at its first close.
- **Cached until the index's next sync**, with the turns in the key, and worked out by `MarketStatisticsPrewarmJob`.

## Consequences

- S&P 500 closes to December 30, 2026: three months after the first rise, lower in 6 of 7 cases (the median −5.9%),
  against 31% of any day since February 1994; random groups of seven ordinary days were higher as seldom 0.3% of the
  time. A year after, higher in 5 of 6, against 80% of any day. After first cuts, nothing stands out.
- The two first cuts that fell most, January 2001 and September 2007, came a few months before recessions dated by
  the NBER; the page names them and nothing else of why the Fed acted.
- Published tables that count from the close before the decision, or from 1990 for any day, give other figures: any
  day since 1990 is about +1.2%, +3.1% and +11.8% after a month, three months and a year, against +1.3%, +3.4% and
  +12.8% since 1994.
