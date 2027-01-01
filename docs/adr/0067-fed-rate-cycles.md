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
- **The turn under way is kept apart.** The counts, the middle ones and the test against chance are those of the
  turns before the last one, the one under way; the opening sets that one beside them ("this time, it was lower too"),
  and its table says what its footer leaves out.
- **Chance, against ADR 0045.** ADR 0045 shows no share under 20 cases. This page shows it from 5 earlier turns of a
  kind, so that it can say how often luck goes as far, but never calls a gap special under 20: it says instead that
  it asks ten such questions (two kinds, five periods) and how often chance alone makes one of the ten rare
  (`MarketEvents::ManyQuestions`: one group of ordinary days per kind, drawn 10,000 times and followed over every
  period; which counts are rare comes from the binomial odds, as a count right on the 2.5% line would otherwise fall on
  either side from one close to the next). That is ADR 0045's "one question in twenty looks special by luck" in this
  page's numbers: about 12% with 6 earlier turns of each kind. The groups for each question are drawn 10,000 times,
  not 1,000, and shares under 1% read "under 1%": at 1,000 the same share jumped between 0.1% and 0.7% from day to day.
- **One rule for a side.** A change counts as higher above zero and as lower otherwise, as `EventOutcome` counts
  rises; one that rounds to 0.0% reads "about unchanged", never "0.0% higher" or "0.0% lower".
- **The opening is written from the data**, for each day of a turn:
  - the decision entered, its first close not in yet: the Fed turned on that date, the first close to count from isn't
    in yet, then what followed the earlier turns of its kind a month and a year later; the chart opens on its kind with
    no line standing out, and says the new line starts at its first close;
  - at that close: the clock starts there, with nothing to measure yet, then the same;
  - before a month: how far the index went in so many sessions ("about unchanged" included), then the same;
  - from a month: the earlier turns at the longest period reached, on this one's side, beside any day, then this one
    apart, then a year later (or two once a year has passed), then chance at that period.
- **A new decision needs no code of this page, but a person enters its rate** in `FedMeetings::UPPER_BOUNDS`, as
  `/fed-decision-days` already needs. After each meeting (the next is on January 27, 2027):
  1. On the day of the statement, read the new target range on the Fed's statement or its list of changes.
  2. In `app/models/fed_meetings.rb`, replace the `nil` of that meeting's date with the top of the range (`4.0` for
     3.75–4.00%). A meeting that changed nothing takes the rate before it.
  3. Open a pull request; once merged, the deploy carries it. A rise or cut against the last change is the turn under
     way at once: the page says so and that its first close isn't in yet, and counts from that close once the index
     has synced. The cache key holds the turns, so a new turn is worked out on the next visit.
  4. A change between meetings goes in at its own date, as in 2001 and 2008.
  Until a decision is entered, the page names it among those taken and not entered.
- **Cached until the index's next sync**, with the turns in the key, and worked out by `MarketStatisticsPrewarmJob`.

## Consequences

- S&P 500 closes to December 30, 2026: three months after the 6 first rises before September 2026's, lower in 5,
  against 31% of any day since February 1994, and lower after September 2026's too (−8.7%); random groups of six
  ordinary days were higher as seldom about 1% of the time, rare for one question, while chance alone makes one of the
  ten rare about 12% of the time. A year after, higher in 5 of 6, against 80% of any day. After first cuts, no share
  is rare.
- The two first cuts that fell most, January 2001 and September 2007, came a few months before recessions dated by
  the NBER; the page names them and nothing else of why the Fed acted.
- Published tables that count from the close before the decision, or from 1990 for any day, give other figures: any
  day since 1990 is about +1.2%, +3.1% and +11.8% after a month, three months and a year, against +1.3%, +3.4% and
  +12.8% since 1994.
