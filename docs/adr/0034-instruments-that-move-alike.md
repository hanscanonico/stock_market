# 0034 — Instrument pages list what moved alike over a year

- Status: Accepted
- Date: 2026-12-25

## Context

Every instrument page links eight others. Beside those that our guides name together, they were its neighbours in the
alphabet: the page of JPMorgan listed Kingsoft Cloud, Keurig Dr Pepper and Keysight as related instruments. We store no
sector for a stock, but a year of daily closes for all of them, and banks rise and fall with banks.

## Decision

- **Two instruments are peers when the correlation of their daily changes over the past year is 0.5 or more**, within
  one category. A page shows its eight closest, and says how close they are.
- **The changes are taken as they are, without removing those of the market.** On the 1,084 instruments of December
  2026 this gives the lists a reader expects (Exxon: Chevron, ConocoPhillips, EOG), and it can be said in a sentence.
- **0.5 is a floor, not a target.** Some large companies move like nobody else: the closest to Apple was an insurer, at
  0.4. Below the floor a page keeps the list it had, from the guides and then the alphabet.
- **At least 120 days in common**, counted from the first close of the younger one, whose date is kept
  (`since`) so that the page can say so. A day without a price counts as a
  day without a move.
- **Computed once a week in Ruby, into `asset_peers`** (`AssetPeersRefreshJob`, Sundays). The whole matrix takes some
  ten seconds there, against minutes in SQL, and a year of correlation hardly changes in a week.

## Consequences

- An instrument listed less than six months ago has no peers yet, and a new one waits for the next Sunday.
- Two classes of shares of one company, or its shares in two cities, are each other's closest peers.
- Stocks of two continents look less alike than they are, as their sessions end at different hours.
- A page with peers no longer links its successor in the alphabet. Crawlers still reach every instrument through the
  pages of `/instruments` and the sitemap.
