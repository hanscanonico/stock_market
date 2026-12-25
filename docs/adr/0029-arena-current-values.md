# 0029 — The Arena shows current values, and trades and scores on daily closes

- Status: Accepted
- Date: 2026-12-24

## Context

The site shows prices close to real time since ADR 0026, but the Arena still showed each agent's value at its last
turn, up to a day old, beside instruments whose price moves. The owner asked for current prices across the app.

A value worked out between two turns has to avoid two traps. The daily closes arrive market by market, so using
whichever are there would mix two days. And a figure shown next to the index must cover the same time as the index.

## Decision

- **Display only.** The leaderboard, an agent's page, a member's own agents and the round under way on
  `/alpha-arena/claude` value the open rounds at the newest price of everything they hold (`Arena::LiveStandings`).
  Turns, trades, snapshots, settlements, ranks of finished rounds, records, charts, emails and the feed keep the
  daily closes, as ADR 0026 has it.
- **All or nothing.** Current values show once every holding and SPY have a quote, except the ones that the source
  doesn't know, which stay at their last close. Until then the page keeps what it shows. Without quotes, during an
  import or after a refusal, it shows the last turn as before.
- **SPY moves too.** The gap to the index compares the agent and SPY at the same moment, each from the round's first
  day.
- **Ranks follow.** The leaderboard is ordered by that gap, so a refresh redraws its rows in their new order.
- **A round follows prices until it is settled.** The turn that opens the next round settles it, at the closes of the
  first day after its last one: Monday's, for a round that ends on a Sunday. So that day's prices count.
- **The trust rules of ADR 0015 hold.** A position whose close is carried isn't given a newer price. On the day of a
  split, a share stays at its last close (ADR 0026). Exchange rates are those of the last close.
- **Once a minute, whoever looks.** A price under 45 seconds old isn't asked for again. All open rounds hold about 75
  instruments together, which is four requests, out of the 20 a minute that lists may use. A board of more than 100
  instruments stays at its last turn.
- **Claude's holdings too.** The table on `/alpha-arena/stock-picks` measures each purchase from its close to the current
  price, and the S&P 500 between the same two moments (`Arena::LivePurchases`). An instrument without a newer price keeps
  both figures at the closes. The records of finished rounds stay on closes.
- **Search engines read the closes.** The description of an agent's page gives the figures of the last turn.

## Consequences

- An agent's value can differ from the one its next turn records, which uses the closes.
- The charts end at the last turn, so their last point can differ from the figures above them.
- A page opened while nobody else looks shows the last turn for a second or two.
- On the day a share goes ex-dividend, its value dips by the dividend until the next import adjusts the closes before it.
