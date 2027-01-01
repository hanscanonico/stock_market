# 0072 — Stock market holidays: the published calendars ahead, the rules of each closing day behind

- Status: Accepted
- Date: 2027-01-01

## Context

"Is the stock market open today" and "stock market holidays 2027" are among the questions most typed about markets.
`NewYorkSession` and `ParisSession` already hold the closing days and short days the exchanges publish, and "Markets
today" writes from them when New York opens again. No page listed the days, and none of the published lists says what
prices did around them.

## Decision

- **One page, `/stock-market-holidays`**, in the group of calendars of the statistics, English and French. Its title
  carries the years it lists: this year and the next, as far as New York has published. Each line of the past figures
  has an anchor by name (`#martin-luther-king`), each day of the calendars one by name and year
  (`#martin-luther-king-2027`, `#paris-good-friday-2027`); there is no page per closing day.
- **The dates ahead come from the exchanges' calendars only**, through the session classes: New York to the end of
  2028 and Paris to the end of 2027 (nyse.com/trade/hours-calendars and euronext.com/en/trading/trading-hours-holidays,
  read on 2027-01-01). Past the last day an exchange published, the page lists nothing and says that the year isn't
  published yet. `HandKeptListsCheckJob` already warns a month before a calendar ends. Short days are named by rule
  (the Friday after Thanksgiving, July 3, December 24 and 31), which the session specs already hold them to.
- **The top line reuses the words of "Markets today"** (`ExchangeHoursHelper`): open until when, or closed and why,
  and when the next session opens, in Paris time on a French page, so that the weeks when the two cities change their
  clocks on different dates follow from the time zones. A French reader sees Paris first, as on "Markets today".
- **A page left open or shown again from the history doesn't keep saying "open".** The top line sits in a frame that
  gives the next opening or close of the exchanges it names; `reload_at_controller.js` loads the frame again from the
  page's address once that time has passed, and at once on a page restored from Turbo's cache. An answer with the same
  time isn't loaded again, so a device clock ahead of the server can't loop.
- **The past closing days are inferred, not listed.** `NewYorkHolidayRules` gives the date each closing day the exchange
  keeps today would fall on, in each year since 1950: Good Friday from the date of Easter, a Saturday's holiday on the
  Friday before and a Sunday's on the Monday after, no New Year's Day when January 1 is a Saturday, Memorial Day on May
  30 before 1971, Martin Luther King Jr. Day since 1998, Presidents' Day since 1971, Juneteenth since 2022. A date counts
  only when the S&P 500 has no close on it, so a rule date on which the exchange traded (Saturday holidays in the
  1950s) drops out by itself. The exchange's other closings (elections, funerals, storms, September 2001, the
  Wednesdays of 1968) are never named, so a close merely missing is never taken for a closing day.
- **A closing day the exchange shut with the day next to it is left out** and named on the page: the sessions around
  it aren't those of the closing day alone. With production closes: Christmas 1956 and 1958, Memorial Day 1961,
  Independence Day 1968 and New Year's Day 2007.
- **The figures** (`MarketHolidays::AroundService`, S&P 500 without dividends): for each closing day, how often the
  session before rose, since 1950 and since 1990, and the session after since 1950, each column beside the share of all
  sessions over the same years. A closing day with fewer than 20 cases shows its number and no count, as ADR 0045 shows
  no share under 20 (Juneteenth). The opening sets 1950 to 1989 beside 1990 on, tests the later count against random
  groups of as many sessions (`MarketEvents::Chance`, 10,000 draws), gives the middle session before beside any
  session, and says that the lead is no reason to trade.
- **Cached until the index's next sync**, and worked out by `MarketStatisticsPrewarmJob`.
- **The calendar file of `/market-dates` gets the closing days of both exchanges** as whole-day events
  (`closed-new-york-<date>`, `closed-paris-<date>`), after the events already there, whose identifiers and lines are
  unchanged. They aren't added to `MarketCalendar`, which `/market-dates` lists; that page gets one link here.

## Consequences

- Production closes to December 31, 2026: 610 closing days since 1950. The session before rose 213 times out of 286
  (74%) from 1950 to 1989, against 53% of all sessions, and 187 times out of 324 (58%) since 1990, against 54%; random
  groups of 324 ordinary sessions rose as often about 8% of the time. The session after rose 326 times out of 610
  (53%), as often as any session. Since 1990 the middle session before moved +0.11%, against +0.06%.
- The share pictures (`public/share/market_holidays-*.png`) are fixed files, dated on the picture and listing 2027.
- When an exchange publishes a new year, its dates go in its session class as before, and the page, the calendar file
  and the top line follow.
