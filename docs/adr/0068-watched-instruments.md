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
- **The rule reads the last close known when the asset traded closes.** `Assets::CloseOrder` ranks the closes of
  one date: Asia-Pacific currencies, then Europe, then the Americas and everything else, then forex and futures
  (their day ends after New York's), then coins (midnight UTC). If the instrument closes later than the asset, its
  close of the same date isn't known yet and the rule reads it through the day before; otherwise through that day.
  The VIX and US shares share a session. So a Tokyo or a European share reads the VIX of the day before, a US share
  reads the Nikkei of the same day, and a coin reads Friday's VIX all weekend. `Arena::WatchedClose` holds the rule;
  `Arena::StoredMarket` passes the date to the SQL answers (`as_of`), `Arena::Replay::Market` steps back its bars.
- **A close more than one weekday old counts as missing**, the wait of [ADR 0023](0023-closed-markets.md): a
  weekend and one holiday, no longer. Then the condition can't be told, so a buy rule doesn't buy and a sell rule
  doesn't sell. A coin can watch the VIX over a weekend; a VIX silent for two weekdays (a storm, 2001) stops it.
- **Only "is above" and "is below".** A crossing is one close to the next, and the two markets' closes don't come on
  the same days.
- **A price against a plain number only on an instrument named**, in that instrument's unit: points for an index, a
  rate for an interest rate, otherwise its currency. A number more than ten times away from every close the instrument
  ever had is refused, with its range. The sentence writes the unit ("the VIX is above 30", "LVMH is above 600
  EUR").
- **An instrument that stops being quoted** leaves the saved rule in place: its conditions can't be told, so the
  rule never trades, and the strategy's sentences say so. A new strategy can't name one, nor one with fewer than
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
