# 0068 — A rule can read another instrument, at its last close known on the day

- Status: Accepted
- Date: 2027-01-01

## Context

A rule read only the asset it trades ([ADR 0020](0020-arena-rules.md)). Well-known ideas read something else: buy
the S&P 500 when the VIX closes above 30, hold TQQQ while QQQ is above its 200-day average. The instrument read and
the asset traded can close hours apart, on days that don't match: Tokyo before New York, a coin at the weekend, the
VIX on a European trading day that is a US holiday.

## Decision

- **Each condition may name one other instrument (`watch`, a symbol).** Without it the rule reads the asset traded,
  as before. `watch` comes last in the rule's config and is left out when empty, so a strategy saved before keeps
  the same config, fingerprint, words and trades. A symbol that Yahoo renamed is stored as its successor.
- **The rule reads the last close known when the asset traded closes.** It reads the instrument's close of the same
  date only when both are in one session, or when the instrument's close is set before the asset's on every weekday
  since 1990, whatever the clocks do; otherwise it reads through the day before. `Assets::CloseOrder` holds each
  session's zone and the earliest and latest local time its close can be set at, from the exchanges' own pages
  (January 2027): the random end of the closing auction, and every change of hours since 1990.

  | Session | Close set at, local time |
  |---|---|
  | New York (shares, ETFs, US indexes) | 16:00 |
  | Toronto | 16:00 to 16:10 |
  | São Paulo, Mexico | 15:00 to 18:00 and 15:00 to 17:00 in New York's time: both move their hours with its clocks |
  | Futures | 11:48 to 17:00 New York: first settlement (cocoa) to the end of the trading day |
  | Currencies | midnight London, where the source ends their day ([ADR 0026](0026-live-quotes.md)) |
  | Coins | midnight UTC |
  | Euronext (Paris, Amsterdam, Brussels), Madrid | 17:35 to 17:36 |
  | Xetra | 17:35 to 20:00 (20:00 until November 2003) |
  | Euro Stoxx 50 | 17:30 to 18:00 Frankfurt |
  | London | 16:35 to 16:36 |
  | Vienna | 17:30 to 17:36 |
  | Stockholm | 17:29 to 17:30 |
  | Tokyo | 15:00 to 15:30 (15:30 since November 2024) |
  | Hong Kong | 16:00 to 16:10 |
  | Sydney | 16:00 to 16:12 |
  | Seoul | 15:00 to 15:30 |
  | Taipei | 13:30 to 13:33 |
  | Singapore | 17:00 to 17:06 |
  | Mumbai | 15:30 to 15:40 |

  So a US share reads the Nikkei and the FTSE of the same day, Sydney reads the Hang Seng of the day before and Hong
  Kong Sydney's of the same day, Tokyo and Sydney read each other's day before (Sydney's summer time), and so do London
  and Paris, New York and Toronto, New York and the futures. A share of an exchange with no hours here (a suffix on no
  list) and the Treasury yields, whose close has no published hour, read everything through the day before, and
  everything reads them so. The close of the day before is always known: every session's close of a date comes before
  any session's close of the next. SIX Zurich (17:30) is quoted by no instrument yet. `Arena::WatchedClose` holds the
  rule; `Arena::StoredMarket` passes the date to the SQL answers (`as_of`), `Arena::Replay::Market` steps back its bars.
- **A round's first day counts from the close it trades at.** It buys at the last close, which can be days old
  ([ADR 0023](0023-closed-markets.md)): a share bought on a Saturday, at Friday's close, reads what Friday's close could
  know, not the coin's Friday close, set hours after the share's.
- **The VIX counts as New York's session**, though its close is set at 16:15, a quarter of an hour after the shares'
  (Cboe's methodology ends its regular hours there). Replayed on production closes since March 1993, buying SPY
  above 30 and selling below 20 makes 5.42% a year with the VIX of the same day and 5.06% with the day before, a fall
  of 44.7% in both and 50 trades in both, against 10.60% a year for holding SPY: the conclusion is the same. A reader
  of the rule means the VIX of the day, the figure quoted with the day's close, so the same day stays.
- **On a calendar they share, a missing close is unknown.** When the asset traded has a close on the day and the
  instrument of the same calendar (New York's with the VIX; Euronext's three cities) has none, the condition can't be
  told, rather than read the day before as a holiday: the live run would trade on it and a later replay, once the
  bar is stored, would not. On a real holiday neither has a close, and the rule reads the last one. Between calendars
  the app can't tell a holiday from a missing bar, so a market on another calendar reads its last close, within the
  wait below.
- **A close more than one weekday old counts as missing**, the wait of [ADR 0023](0023-closed-markets.md): a
  weekend and one holiday, no longer. Then the condition can't be told, so a buy rule doesn't buy and a sell rule
  doesn't sell. A coin can watch the VIX over a weekend; a VIX silent for two weekdays (a storm, 2001) stops it.
- **Only "is above" and "is below".** A crossing is one close to the next, and the two markets' closes don't come on
  the same days.
- **A price against a plain number only on an instrument named**, in that instrument's unit: points for an index, a
  rate for an interest rate, otherwise its currency. A number more than ten times away from every close the instrument
  ever had is refused, with its range, and so is a rate under 1 whose hundredfold it has closed at (0.05 for 5%). The
  sentence writes the unit and names a rate or a pair as a sentence does: "the VIX is above 30", "LVMH is above
  €600", "the US 10 Year Treasury yield is above 4.5%", "the EUR/USD rate is above 1.1". London funds quoted in pence
  are stored in pounds ([ADR 0009](0009-stored-bars-follow-the-source.md)), and so are their rules.
- **An instrument that stops being quoted** leaves the saved rule in place: its conditions can't be told, so the
  rules that read it are never met, and the strategy's sentences say so. A stop-loss still sells. A new strategy can't name one, nor one with fewer than
  two bars. A test can't start before the instrument has the history its indicator needs.
- **Alerts under a test** name the instrument read. A price against a number is a price alert's, not an indicator
  alert's, so that side is not offered.
- **Two ready-made tests name their assets** (`symbols` in `config/arena_rule_templates.yml`): the VIX above 30 on
  SPY from 1993, and TQQQ on QQQ's 200-day average from April 2010. They run on their own asset only, stay out of
  the studies that run every template on every asset (`RuleTemplate.all`; `RuleTemplate.every` has them), and renew
  after each close like a single-asset test: two replays of under ten seconds a day in the backtests lane.
- **Searches and alerts don't read another instrument yet.**

## Consequences

- On a copy of the production database, every saved agent and backtest (398) and every ready-made test (187) keeps
  the same config, fingerprint, label, sentences and alerts in English and French, and replays of saved tests give
  the same trades.
- A watched condition costs a replay about what a rule of the asset's own costs: one more series in memory and
  one answer per asset and day. 583 US shares over three years: 12 s with one rule of their own, 15 s with a
  second, 15 to 16 s with the VIX or the VIX and QQQ instead, about 20 MB more. The daily run doesn't change
  (0.1 s for the list).
- The ticket's figures traded at the close after the signal; the Arena trades at the signal's close, so its figures
  differ a little.
