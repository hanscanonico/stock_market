# 0032 — An indicator alert can also be checked during the session

- Status: Accepted
- Date: 2026-12-24

## Context

Indicator alerts are checked on daily closes (ADR 0002), so the email about an RSI below 30 leaves the next morning.
Current prices (ADR 0026) say during the session where the indicator would stand if the day ended there, and the
alerts page shows it (ADR 0030).

## Decision

- **The user asks for it, alert by alert** (`indicator_alerts.during_session`). A value read before the close can end
  the day on the other side, so the daily close stays the default. An alert checked during the session is still
  checked on the close.
- **Only for indicators that need a price and nothing else** (`price_alone` in `config/indicators.yml`), on both sides
  of the condition. The day's high, low and volume are not final before the close.
- **The current price stands for today's close**, after the stored closes. A crossing compares it with the last close.
  That takes the close of the day before, which the nightly sync brings: until then nothing is checked, nor shown on
  the alerts page. Coins wait from midnight to 04:15 UTC. After a holiday, shares and indexes count as complete if
  the source's previous close is the last one stored; currencies, futures and rates, whose previous closes differ
  from the stored ones, wait for the next day.
- **`CheckSessionAlertsJob` runs every five minutes**, in turn with the price alerts and the watchlists, and reads
  prices as they do, at most five requests a run. Only a price made while the market is open counts.
- **An alert goes off once a day at most.** The day's date is claimed as it is for a close, so the check of the next
  morning doesn't send it again, and "only once" works as before. The cooldown of these alerts counts hours, where
  that of the others counts days: coins are quoted around the clock, so two days can be ten minutes apart.
- **The email gives the price, its time and the value**, and says that the day wasn't over.

## Consequences

- A condition met only between two checks, or undone by the close, is missed or announced: that is the user's choice.
- An alert set during the session goes off at once if its indicator has already crossed since the last close.
- The evening trades of a future, after 18:00 in New York, count in the day that is ending there.
- Nothing is checked during the session on the day of a split, nor with the `live_quotes` switch off.
