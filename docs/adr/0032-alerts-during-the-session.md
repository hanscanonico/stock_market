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
- **`CheckSessionAlertsJob` runs every five minutes**, in turn with the price alerts and the watchlists, and reads
  prices as they do, at most five requests a run. Only a price made while the market is open counts.
- **An alert goes off once a day at most.** The day's date is claimed as it is for a close, so the check of the next
  morning doesn't send it again, and the cooldown and "only once" work as before.
- **The email gives the price, its time and the value**, and says that the day wasn't over.

## Consequences

- A condition met only between two checks, or undone by the close, is missed or announced: that is the user's choice.
- An alert set during the session goes off at once if its indicator has already crossed since the last close.
- Nothing is checked during the session on the day of a split, nor with the `live_quotes` switch off.
