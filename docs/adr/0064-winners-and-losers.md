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
    otherwise. A bar whose range doesn't hold its close (no high or low stored) is judged by its close alone. A kept
    position with no close since the one it was bought at isn't counted.
  - **Each day's own prices, dividends left out**, as Odean left them out. Stored bars follow the source (ADR 0009):
    a dividend lowers every earlier bar, and a split rescales them. `Arena::StoredCloses` puts back in each bar the
    dividends paid after it, as `QuotedClose` does, and keeps the splits at today's scale. The price paid goes on the
    same basis: restated from the close it was bought at where the purchase recorded it (ADR 0024), with the
    dividends paid after that close put back; before 2026-12-23 purchases didn't record it, and the price paid is
    divided by the splits since the close it matches within five bars on or before its day, else the one its day
    traded at (`PricedDay`). Some runs then bought at the close before, not yet replaced: Breakout Hunter bought U
    on 2026-11-07 at the close of 11-05, so its bar of 11-06 is a close since its purchase, and counts.
  - **Exactly at the price paid** after costs: neither. **Partly sold**: the part sold is judged by its price; what is
    left keeps its price paid. **Topped up**: the price paid is the average, as `Arena::Position#add` keeps it.
    Neither happens to a ranking strategy today. **Bought and sold the same day**: not counted.
  - **Once that day.** Each round's agent decides for itself, but a version that keeps or sells a name held in several
    rounds at once counts once that day: positions are counted by version, name, day, sold or kept, and gain or loss.
    A name sold in one round and kept in another counts as both, once each (44 times on production). On 2027-01-01
    that left 721 of 910 positions for the three ready versions. The bars, the table by size and "Did it pay?" all
    count them so.
  - **A sale without costs** is a takeover's payout (ADR 0016) or a feed that stopped (ADR 0017): no choice, so that
    position isn't counted that day. **The end of a round** isn't a sale and has no trade.
- **Model versions apart**: a Claude agent's day counts for the model of its succeeded decision that day. A version
  needs 50 positions, winning and losing both, before its bars show; until then it says how many it has, or which
  side it lacks, and stays out of "together", of the table by size and of "Did it pay?". Two house rules, Breakout
  Hunter and Dog Catcher, are counted in the rounds a Claude agent played too. Only listed house agents count;
  members' agents never do.
- **By size of gain or loss**: every day a ready version decided, with a sale or not. Every position, sold or kept, is
  placed by the day's close against the price paid, on the same basis, the range aside: that rule drops the kept
  positions near the price paid and never a sale, which made the table look flat near zero.
- **Did it pay?** Over the four weeks after each day with a sale, the winners kept against the losers sold: each
  name's change from that day's close to its last within 28 days (at least 21 days on), in its own currency, less the
  S&P 500's (SPY) between the same closes, as `ShortlistOutcomesService` measures; a cash takeover in those weeks
  counts at the deal's price. Both closes are stored ones, so a dividend in those weeks counts, as in the returns
  Odean measured. Days a few apart share most of their four weeks, so they aren't independent: the days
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

- On a copy of production on 2027-01-01, each choice once that day: Claude together (Haiku, Sonnet and Opus 5.5)
  sold 30% of its winning positions (99 of 328) and 80% of its losing ones (313 of 393); Haiku 42% and 84%, Sonnet
  26% and 82%, Opus 5% and 63%; Breakout Hunter 60% and 96%, Dog Catcher 80% and 52%. By size, from losses of 10% or
  more to gains of 10% or more: 52%, 44%, 37%, 27%, 15%, 10%, 6% and 2% sold. "Did it pay?": 27 days in 2 blocks,
  too early.
- Counted once per round instead, together sold 118 of 412 winners and 402 of 498 losers, the same 520 sales. An
  independent count by the reviewer, with the price paid restated from the close of the day the purchase traded at,
  moved 35 kept positions of the ready versions from one side to another; this rule moves 29, as it sets each
  purchase that traded at an earlier close against that close.
- The work takes about 400 to 500 ms and 43 queries, in the job. The page reads it with no query of its own: 54
  queries, as before the section.
- The figures first reported in the idea (20% of winners sold, 58% of losers) judged every position by its close.
- Odean's people traded real money and paid tax; the models play fake money and choose from lists that favour what
  has been rising. The page says both beside the bars and calls the habit neither good nor bad.
