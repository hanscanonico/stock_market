# 0058 — After an IPO: a checked list of first days, every return from the first close

- Status: Accepted
- Date: 2026-12-31

## Context

`/after-an-ipo` sets a new stock, such as SpaceX (June 2026) or Anthropic (November 2026), beside earlier ones at
the same age. The stored history of a stock can't say whether it starts with an IPO. Of the US-dollar stocks whose
prices start since 2004, many begin with a spin-off, a merger with a blank-check company, a relisting after
bankruptcy, a reverse merger or a foreign company that only added a US listing. Others start a few days late or
early: the source sometimes stores the pricing day, with no trades, at the offer price (GoDaddy, Shopify, Pure
Storage, FTAI, Venture Global), or grey-market days before the listing (Ally, VICI).

## Decision

- **`config/ipos.yml` lists the stocks by hand**: the first regular day on a US exchange, the offer price (none for
  a direct listing), the name it listed under when it has changed, and a source for both (a filing, a press release
  or a news report of the day). `IpoList` reads it. A stock is added on the day it joins the site.
- **Kept**: companies that sold shares to the public as they listed in the US, carve-outs included, and direct
  listings. 15 had been listed before and came back after a buyout, a takeover or a bankruptcy (Dollar General, HCA,
  Hilton, Kinder Morgan, GM, Delphi, Equitable...): `returned:` marks them, with a source, and the list says so. **Left out**: spin-offs, SPACs, relistings, foreign companies already
  listed elsewhere (argenx, SK hynix), a listing that is another company's (T-Mobile US carries MetroPCS's), and
  stocks whose stored first close isn't the first day's or doesn't match the reported one (Builders FirstSource,
  Douglas Emmett, Extra Space, Kite Realty, Leidos, Safe Bulkers, Venture Global, Blackstone, Affirm).
- **Every return starts at the first close**, a price anyone could get. Stored closes take in dividends and splits
  (ADR 0009), so returns are ratios of stored closes, and the first close is shown at the price of its day: each
  later dividend multiplied the closes before it by 1 - dividend / the close before it, which
  `QuotedClose` undoes exactly, with the splits. The offer price is shown and never used for a return.
- **One query a sync**: `Ipos::AgesService` folds each stock into one row in SQL (growth up to 1,260 sessions, the
  days of the periods, and only the bars the undo needs), and caches the growth as 4-byte floats. A stock's page
  decides its link from `config/ipos.yml` alone: a stock is young while it is under five years old.
- **Beside SPY over the same days**, never the index, which leaves dividends out. Periods are sessions of the stock
  (21, 126, 252, 756 and 1,260). A stock too young for a period isn't counted in it. The new stock is compared with
  the stocks listed before it that are at least as old.
- **The figures flatter, and the page says so beside them**: the list holds names still known, so Jay Ritter's
  count over all 9,195 US IPOs of 1975 to 2021 (Table 16e, from the first close) sits under the table, with what
  he leaves out and his middle one for the 4,112 companies with $100 million of sales or more (Table 16e, Panel B),
  the closest to this list: +2.6% after three years, 48.8% at or below their first close.
- **The chart draws the earlier stocks as two bands** (the middle 80% and the middle half) sized to the pale band at
  the last session drawn, and says how many stocks stood above and below it there.

## Consequences

- The page follows each stock at every sync, with no step after deploy; the share pictures are fixed files, dated.
- Checked on 2026-12-31: 149 stocks. The first close worked out from the stored bars matched one reported for the
  day (or derived from a reported first-day return) within 0.5% for 139 of them. For the other 10, nine listed
  before 2007 and Diamondback, no close of the day was found: their first day and offer price rest on one source.
  15 candidates were left out: the 14 above, and Chart Industries, which the site no longer follows.
- A stock bought for cash stops at its last close (MarketAxess) and the list says to which date.
  First Republic Bank and Luckin Coffee kept trading after their fall, so they stay.
- Bars the source rescaled wrongly move a stock's figures until they are fixed in the stored bars (ADR 0009).
