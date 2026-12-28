# 0017 — A stale holding is sold at its last close, and a frozen bar can't be bought

- Status: Accepted
- Date: 2026-12-20

## Context

ADR 0016 pays a cash takeover's deal price, but only once someone records the deal. Until then, ADR
0015 refuses every trade on a stale quote. A held stock that stops quoting can't be sold, the
rebalance reports a skipped sell every day for every round that holds it (RUBY-RAILS-W, 75 events
for AES), and the position stays until a PR records the takeover. This happened with QRVO, WBD,
TECH and AES.

Agents also bought TECH on 2026-12-05 and 2026-12-07, and AES on the same days, after both had
delisted. Yahoo's last bars for them were not sessions. TECH's 12-02 bar repeats the 12-01 close
on zero volume. AES's 12-03 and 12-04 bars repeat 12-01's OHLC and its 74,496,917 volume. A bar a
few days old is inside `Quotes::MAX_STALENESS_DAYS`, so the buys went through. The all-weather
strategy favours a flat price, so it picked them.

## Decision

- **A stale holding is sold at its last close.** At each rebalance, before planning, a held position
  whose quote is `stale_price` is closed at that quote's close, with no fee, since no broker fills it.
  This applies only while the site still has prices for another asset of the same category and currency.
  A whole market going quiet is a holiday or a sync outage, not a delisting: those positions stay carried,
  as in ADR 0015. A missing FX rate leaves the position for the next rebalance. (Amended 2026-12-28: the
  check read the agent's own universe, so the only stock of a short list was never sold.)
- **Each exit is reported once** to Sentry ("Arena position exited at a stale close"). If the exit
  was a cash takeover, recording it (ADR 0016) still pays the deal price to rounds that haven't
  reached the exit yet.
- **A frozen bar can't be bought.** A newest bar whose close equals the previous bar's close, with
  zero volume or the same volume, gets the reason `frozen_price`. Buys refuse it. Sells may fill at
  its close, which is the last real price. Valuation uses that close as the day's price, not as a
  carry: the agent page adds no "Priced as of" note, and settlement doesn't report it.

## Consequences

- A recorded takeover is still paid at the deal price when it is recorded within the staleness
  window. After that, the position has already been sold at its last close, which for a cash deal
  sits within cents of the deal price.
- A trading halt longer than `MAX_STALENESS_DAYS` sells the position at the close before the halt.
  This is fake money, and halts that long are rare.
- An outage that hits one category does not sell anything: the check counts quoting assets per category
  and currency. Taiwan's index is kept over the New Year holiday, eight days or more without a price.
- A real session that closes unchanged on exactly the previous volume can't be bought that day.
  An index that reports no volume and closes unchanged can't be bought that day either.
- Both engines run the rule (ADR 0013), so backtests sell stale holdings too.
