# 0015 — One Arena quote, carried and never zeroed

- Status: Accepted; a recorded cash takeover is quoted at its deal price instead (ADR 0016); a stale holding is sold at its last close, and a frozen bar refuses buys (ADR 0017); a share that moved with nothing traded is refused (2026-12-22)
- Date: 2026-12-06

## Context

Trading and valuation answered "what is this asset worth in USD on day D" with different rules
(STO-23). `Arena::Rebalancer` refused a missing, stale, implausible or unconvertible price and said
why. `Arena::Valuation` read the newest close with no checks, and counted a position as 0 when its
close or FX rate was missing. Settlement takes its final value from valuation, so a data gap on the
settle date became a loss in the round's official return and rank. Nobody had chosen that.

Production on 2026-12-06 had no open-round position affected. But QRVO settled two rounds on a close
a month old, and 13 settled positions in `EURDKK=X` and `EURNOK=X` have no USD pair any more.

## Decision

- **One quote.** `Arena::Quotes`, over either engine's market (ADR 0013), gives each asset its
  newest trusted close on or before D, that close in USD at D's rate, and a reason when the day's
  own close can't be used: `missing_price`, `stale_price` (older than
  `Quotes::MAX_STALENESS_DAYS`), `implausible_move` (more than ×10 either way day over day) or
  `missing_fx_rate`. A stale quote keeps its last close. After an implausible move the quote
  looks one bar further back: if the newest close agrees with the bar before the jump, the jump
  was the bad bar and the newest close stands; otherwise it falls back to the previous close.
- **A share can't move with nothing traded** (added 2026-12-22). A stock or ETF whose newest bar has a new
  close and no volume, after a day with some, gets `untraded_move`: it can't be bought or sold, and it is
  valued at the close before. EQQQ.L's 2026-12-18 bar was 29% above the day before on zero volume, and 14
  rounds bought it. In ten years of production bars only 70 stock and ETF bars match, all but two within 5%.
  Futures are left out: they settle at a new price on days nobody trades them, as palladium did 21% lower on
  2020-03-13.
- **Two readers.** Trading refuses any quote with a reason, as before. Valuation uses it anyway: a
  position is **carried** at its trusted close, or at `entry_usd_price` when no USD close exists.
  A data gap is not a market loss. The one exception is a position with no `entry_usd_price`
  and no USD close, which still counts as 0; production had none on 2026-12-06.
- **No limit, no write-off.** A carried value holds until settlement, which runs on schedule.
  Rounds last two months at most, and a symbol usually stops quoting after a merger or rename, not
  a wipe-out.
- **Derived, never stored.** Quoting again on the same date reproduces the carry. Settlement
  reports carried positions to Sentry once, and the agent page says "Priced as of" or "Valued at
  entry price" next to them.

## Consequences

- A rewrite of old bars (`data:refresh_history`) can change the carry of a round settled long ago.
- A real ×10 move in one day is valued at the previous close for that day. The next day's bar is
  plausible against it, so the book catches up a day late.
- A bad stretch longer than one bar is not recognised: after two bad bars the quote trusts them.
