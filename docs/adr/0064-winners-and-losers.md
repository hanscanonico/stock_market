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

- **Counted as Odean did** (p. 1781): only on a day with a sale, in a round that held two positions or more as the day
  began. A position bought that day isn't counted. In dollars, with the costs of the purchase and of a sale
  (`FeeSchedule`), as Odean added commissions to the purchase and took them off the sale.
  - **A position sold** is a gain or a loss by what the sale brought in after its costs (the trades' `cash_delta` per
    share), against the price paid as the ledger held it when it sold. The stored closes of that day may have moved
    since, as later dividends lower a series, so they don't judge a sale.
  - **A position kept** is a paper gain only if the low and the high of the day the run traded at (`PricedDay`) are
    both above the price paid, after the costs a sale would have had; a paper loss only if both are below; neither
    otherwise. Its price paid is restated from the close it was bought at where the purchase recorded it (ADR 0024),
    so a split changes nothing; positions bought before 2026-12-23 don't record it and keep the price paid. A bar
    whose range doesn't hold its close (no high or low stored) is judged by its close alone. A kept position with no
    close since its purchase isn't counted: its only bar is the one it was bought at.
  - **Exactly at the price paid** after costs: neither. **Partly sold**: the part sold is judged by its price; what is
    left keeps its price paid. **Topped up**: the price paid is the average, as `Arena::Position#add` keeps it.
    Neither happens to a ranking strategy today. **Bought and sold the same day**: not counted.
  - **One choice once.** A version that keeps or sells a name held in several rounds at once makes one choice that
    day, counted once: positions are counted by version, name, day, sold or kept, and gain or loss. On production on
    2027-01-01 that made 727 choices of 917 positions for the three ready versions. The bars, the table by size and
    "Did it pay?" all count choices.
  - **A sale without costs** is a takeover's payout (ADR 0016) or a feed that stopped (ADR 0017): no choice, so that
    position isn't counted that day. **The end of a round** isn't a sale and has no trade.
- **Model versions apart**: a Claude agent's day counts for the model of its succeeded decision that day. A version
  needs 50 positions, winning and losing both, before its bars show; until then it says how many it has, or which
  side it lacks, and stays out of "together", of the table by size and of "Did it pay?". Two house rules, Breakout
  Hunter and Dog Catcher, are counted in the rounds a Claude agent played too. Only listed house agents count;
  members' agents never do.
- **By size of gain or loss**: every day a ready version decided, with a sale or not, under the same rule; a kept
  position is placed by the day's close once its low and high put it on one side.
- **Did it pay?** Over the four weeks after each day with a sale, the winners kept against the losers sold: each
  name's change from that day's close to its last within 28 days (at least 21 days on), in its own currency, less the
  S&P 500's (SPY) between the same closes, as `ShortlistOutcomesService` measures; a cash takeover in those weeks
  counts at the deal's price. Days a few apart share most of their four weeks, so they aren't independent: the days
  are grouped in blocks of 28 days from the first, and `Arena::DrawnDays` redraws blocks, not days, and leaves one
  block out at a time to test the result. The range is the span that 9 redrawings in 10 of those blocks give.
  "Too early to say" holds while the days cover under six months or fall in fewer than six blocks: under six,
  leaving one out leaves too few to test anything (`DrawnDays::ENOUGH`, the same six as ADR 0061), and six blocks of
  four weeks are about six months. The range isn't shown under six blocks. "Did trading help?" keeps redrawing its
  starting days, whose rounds don't overlap within a horizon.
- **Stored in the cache, worked out after the daily run.** `Arena::WinnersAndLosersService` reads the positions, the
  sales, the decisions' dates and models (never their payloads) and the stored closes. `Arena::DailyJob` queues
  `Arena::WinnersAndLosersJob` on the `maintenance` lane once every agent had its turn; it works the figures out and
  stores them under one key for four days, so no settlement or decision waits for it. The page only reads that key,
  and works the figures out itself only if the cache lost them.

## Consequences

- On a copy of production on 2027-01-01, with each choice once: Claude together (Haiku, Sonnet and Opus 5.5) sold 31%
  of its winning positions (99 of 318) and 77% of its losing ones (313 of 409); Haiku 43% and 83%, Sonnet 27% and
  76%, Opus 5% and 59%; Breakout Hunter 63% and 95%, Dog Catcher 80% and 52%. "Did it pay?": 27 days in 2 blocks,
  too early.
- Counted once per round instead, the rule gives together 118 of 401 winners sold and 402 of 516 losers. An
  independent count by the reviewer gave 105 of 387 and 415 of 536. The same 520 sales; 13 of them are gains by their
  price and losses by today's closes, which later dividends lowered. Six of the seven other losers are kept positions
  with no close since their purchase, which this count leaves out.
- The work takes about 410 ms and 43 queries, in the job. The page reads it with no query of its own: 54 queries, as
  before the section.
- The figures first reported in the idea (20% of winners sold, 58% of losers) judged every position by its close.
- Odean's people traded real money and paid tax; the models play fake money and choose from lists that favour what
  has been rising. The page says both beside the bars and calls the habit neither good nor bad.
