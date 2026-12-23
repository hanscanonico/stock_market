# 0023 — The Arena trades an asset only on a day it has a price

- Status: Accepted
- Date: 2026-12-23

## Context

The Arena runs every day, because crypto trades every day. On a Saturday the newest close of a share is
Friday's, and an agent could buy at it, then sell at it again on Sunday: two sets of costs for a price
that never moved. From 2026-11-23 to 2026-12-21, 1,272 of the house agents' 3,604 trades outside crypto
fell on a day without a close of their own, and took 34% of the costs paid on them. The Random Monkey,
which stands for luck, redraws its picks daily and lost the most.

A user's own rules already kept to days with a price ([ADR 0020](0020-arena-rules.md)). The other
strategies didn't.

## Decision

- **No bar that day, no trade.** `Arena::Rebalancer` neither sells nor buys an asset whose newest bar is
  older than the run's date. That covers weekends, each exchange's own holidays and a bar that came late.
- **The rest of the plan stands.** The ranking doesn't change. A holding whose market is closed keeps its
  place in the book. A pick whose market is closed keeps its share of the cash until it opens, and isn't
  replaced by the best thing open that day, which would be sold on Monday.
- **A round's first day is the exception.** It trades at the last close, where its S&P 500 line starts
  too. Rounds of a month or more often open on a weekend or on January 1.
- **Claude is asked on days when shares have a close**, and whenever a round opens. Its shortlist is
  almost all shares, funds, indexes and futures, and without a decision it holds its book (ADR 0005).
- **Both engines follow it**, since they share the rebalancer (ADR 0013).

## Consequences

- Open rounds switch on the day this ships. Trades already made stand, and finished rounds don't change.
- An agent can hold some cash over a weekend, after selling a coin whose replacement is a share.
- Backtests of the house strategies pay fewer costs than before. Backtests of a user's rules don't change.
- A holding whose prices stop is kept without a word until it goes stale (ADR 0017), where each day's
  refused sale used to be reported.
