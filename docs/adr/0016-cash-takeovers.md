# 0016 — A cash takeover pays Arena holders the deal price

- Status: Accepted; until a takeover is recorded, ADR 0017 sells the holding at its last close
- Date: 2026-12-13

## Context

Merck KGaA bought Bio-Techne for $73.00 cash per share, and TECH left Nasdaq on 2026-12-02. Yahoo
stopped quoting it. ADR 0015 then left six open Arena rounds holding TECH, carried at its last
close:

- Every rebalance tried to sell it, was refused as `stale_price`, and reported a skipped trade to
  Sentry (RUBY-RAILS-W). This went on until each round settled.
- Agents bought TECH on 2026-12-05 and 2026-12-07, after the delisting, because a close three to
  five days old is inside `Quotes::MAX_STALENESS_DAYS`.

QRVO and WBD went the same way in October.

## Decision

- **Record the deal.** `config/symbols/takeovers.yml` gives each cash takeover its closing day and
  the cash paid per share, in the asset's own currency. `AssetTakeover` reads it. The symbol also
  leaves its category file, so it stops syncing (ADR 0009).
- **The quote is the payout.** From the closing day, `Arena::Quotes` quotes the cash per share,
  dated on the closing day, converted at the day's rate. The quote is trusted. Valuation and
  settlement use it, and a held position is not carried.
- **The position is cashed out.** The first rebalance on or after the closing day closes the
  position at the deal price, with no fee, since no broker fills it. A missing FX rate refuses the
  cash-out like any trade, and the next rebalance tries again.
- **The asset leaves the universe.** From the closing day it can't be ranked or bought, in either
  engine (ADR 0013). Before that day it trades as usual, pinned near the deal price.

## Consequences

- A takeover is only handled once someone records it. Until then ADR 0015 applies: the position is
  carried and the asset stays buyable for up to `MAX_STALENESS_DAYS` after its last bar.
  `MarketDataQualityCheckJob` reports the two signs of one: a stock with no new bar for over 10 days,
  and, the morning after, a session with no trades at an unchanged price.
- Recording a past takeover changes backtests that cross it, and today's open rounds. It does not
  change rounds already settled.
- Stock or mixed cash-and-stock deals are out of scope. They need the acquirer's price, not a
  fixed amount.
- On days between the closing and the next rebalance, the position is valued at the deal price
  but still counted as held.
- A payout in another currency is converted at the rate of the day it is valued or cashed out, not
  the closing day's: until then the round holds that currency's cash.
