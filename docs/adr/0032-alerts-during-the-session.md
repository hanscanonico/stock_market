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
- **Only for indicators that can read a day in progress** (`day_so_far` in `config/indicators.yml`), on both sides of the
  condition. For 20 of the 48 the price is enough. 14 more need the day's high and low so far, which come with the price
  of shares, ETFs, indexes and coins (ADR 0030), and wait for them in the first 10 minutes of a session. Nine need the
  day's volume or its open, and wait for the close.
- **Not for those that follow the size of the day's range**: ATR, mass index, Chaikin volatility, Elder Ray and the
  Keltner channels. The range only grows, so before the close they nearly always read too low, too near zero or too
  narrow. With half of it still to come, in 200 readings of ten US assets, the first three were off by 0.5 to 0.9 of a
  usual day's change and the last two by 0.3.
- **The current price stands for today's close**, after the stored closes. A crossing compares it with the last close.
  That takes the close of the day before, which the nightly sync brings: until then nothing is checked, nor shown on
  the alerts page. After a holiday, shares and indexes count as complete if the source's previous close is the last
  one stored; currencies, futures and rates, whose previous closes differ from the stored ones, wait for the next day.
- **A coin's day before comes from its quote until its close is stored.** At midnight UTC the source empties the bar
  of the finished day and only fills it hours later, a little after 07:00 on December 25, 2026: the catch-up of 10:30
  UTC brings it, the import of 04:15 never. Its quote gives that close as the previous one, within 0.01% of the bar on
  December 23. It is read from ten minutes past midnight and never stored (ADR 0009). The quote says nothing of that
  day's high and low, so the indicators that need them wait for the bar, as do pivot points, which read those of the
  day before.
- **`CheckSessionAlertsJob` runs every five minutes**, in turn with the price alerts and the watchlists, and reads
  prices as they do, at most five requests a run. Only a price made while the market is open counts.
- **An alert goes off once a day at most.** The day's date is claimed as it is for a close, so the check of the next
  morning doesn't send it again, and "only once" works as before. The cooldown of these alerts counts hours, where
  that of the others counts days: coins are quoted around the clock, so two days can be ten minutes apart.
- **The email gives the price, its time and the value**, and says that the day wasn't over.

- **A followed strategy's trade is announced before the close it would be made at.** The test trades at the day's
  close and only runs the next morning, so an email about the trade comes too late to do the same.
  `Arena::UpcomingTradeEmailsJob` runs 27 and 12 minutes before every hour, since the markets of the tested assets
  close on the hour, and asks `Arena::SignalsNow` (ADR 0026) about those that close within half an hour. The price can
  still change until then, and the email says so. `arena_follows.announced_on` keeps the day once
  the email has left, so the second run tries again one that failed. The email of 12:00 UTC (ADR 0021) then leaves
  out the trades already told, and says which ones didn't come. A follow that hasn't
  had the news of the last close announces nothing, as it may hold the other position.

## Consequences

- A condition met only between two checks, or undone by the close, is missed or announced: that is the user's choice.
- An alert set during the session goes off at once if its indicator has already crossed since the last close.
- The evening trades of a future, after 18:00 in New York, count in the day that is ending there. On Sundays they
  count in Monday, as a currency's do: counted in Sunday, an alert would go off again on Monday.
- Nothing is checked during the session on the day of a split.
