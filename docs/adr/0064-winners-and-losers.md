# 0064 — What Claude sells and what it keeps, counted as Odean counted people

- Status: Accepted
- Date: 2027-01-01

## Context

People tend to sell their winning positions and keep their losing ones. Odean (1998, "Are Investors Reluctant to
Realize Their Losses?", Journal of Finance) followed 10,000 accounts at a US discount broker from 1987 to 1993: on the
days they sold something, they sold 14.8% of their positions in gain (13,883 of 93,541) and 9.8% of those in loss
(11,930 of 122,278), Table I. Over the next year the winners they sold did 3.4 points better against the market than
the losers they kept (Table VI, 252 trading days). Claude's page shows the same count for the Claude models.

## Decision

- **Counted as Odean did**: only on a day with a sale, in a round that held two positions or more as the day began.
  Each position held then counts once, sold or kept, in gain or in loss. A position bought that day isn't counted.
- **A gain or a loss** is in dollars, at the close of the day the run traded at (`PricedDay`), against the price paid
  in dollars, with the costs of the purchase and of a sale (`FeeSchedule`), as Odean added commissions. The price paid
  is the position's, restated from the close it was bought at where the purchase recorded it (ADR 0024), so a split
  or a dividend since changes nothing; positions bought before 2026-12-23 don't record it and keep the price paid.
  - **No close since the purchase** (a weekend, a holiday): neither gain nor loss, not counted that day, as Odean left
    out a day whose range held the purchase price. **Exactly at the price paid** after costs: not counted either.
  - **Partly sold**: a sale of part of a position counts as a sale; what is left keeps its price paid. **Topped up**:
    the price paid is the average, as `Arena::Position#add` keeps it. Neither happens to a ranking strategy today.
  - **Bought and sold the same day**: not counted, as it wasn't held when the day began.
  - **Held in several rounds at once**: counted in each, since each horizon's agent makes its own decision. A name
    kept by three agents is three positions, as in three accounts. The range below redraws days, which holds them
    together.
  - **A sale without costs** is a takeover's payout (ADR 0016) or a feed that stopped (ADR 0017): no choice, so that
    position isn't counted that day. **The end of a round** isn't a sale and has no trade.
- **Model versions apart**: a Claude agent's day counts for the model of its succeeded decision that day. A version
  with fewer than 50 positions counted says so instead of its bars, and stays out of "together", of the table by size
  and of "Did it pay?". Two house rules, Breakout Hunter and Dog Catcher, are counted in the rounds a Claude agent
  played too. Only listed house agents count; members' agents never do.
- **By size of gain or loss**: every day a ready version decided, with a sale or not.
- **Did it pay?** Over the four weeks after each day with a sale, the winners kept against the losers sold: each
  name's change from that day's close to its last within 28 days (at least 21 days on), in its own currency, less the
  S&P 500's (SPY) between the same closes, as `ShortlistOutcomesService` measures; a cash takeover in those weeks
  counts at the deal's price. A name kept or sold by one version on one day counts once, however many rounds held it.
  How sure comes from `Arena::DrawnDays`, the redrawing that "Did trading help?" uses (ADR 0061): the days are drawn,
  the range holds 9 draws in 10, and "likely" takes 6 days and a range on one side of zero with each day left out in
  turn. On top of that it says "too early to say" while the days measured cover under six months.
- **Stored in the cache, worked out after the daily run.** `Arena::WinnersAndLosersService` reads the positions, the
  sales, the decisions' dates and models (never their payloads) and the stored closes. `Arena::DailyJob` queues
  `Arena::WinnersAndLosersJob` on the `maintenance` lane once every agent had its turn; it works the figures out and
  stores them under one key for four days, so no settlement or decision waits for it. The page only reads that key,
  and works the figures out itself only if the cache lost them.

## Consequences

- On a copy of production on 2027-01-01 the figures took 460 ms and 43 queries to work out, in the job. The page
  reads them with no query of its own: 54 queries, as before the section. An independent count from the trades, in
  Python, agreed with every row; "Did it pay?" differed only by the takeovers it left out.
- The figures first reported in the idea (20% of winners sold, 58% of losers) left out the costs of a sale and
  counted positions without a close since their purchase; counted as above, it is 18% and 62%.
- Odean's people traded real money and paid tax; the models play fake money and choose from lists that favour what
  has been rising. The page says both beside the bars and calls the habit neither good nor bad.
