# 0061 — Each finished Arena round beside its first purchases, left alone

- Status: Accepted
- Date: 2027-01-01

## Context

The Arena shows trades every day and never said whether they added anything. To tell, each finished round needs a
second result: what the agent would have made had it stopped after its first trading day. Revaluing a round from the
stored bars doesn't give back what settlement saw ([ADR 0054](0054-what-decided-a-round.md)), so a second result
worked out that way would differ from the first even for an agent that never traded again.

## Decision

- **First purchases** are what an agent held at the end of its first trading day of the round, with the cash it had
  left: the costs of that day count, and there is none at the end, as for the round itself.
- **`arena_rounds.kept_value`** is that holding's value at settlement, worked out from the round's own result:
  its final value, less the cash the later trades moved, less the settled value of what it held in the assets they
  touched, plus what the first day held in those assets. An asset no later trade touched keeps its settled value, so
  a round that only traded on its first day gets exactly its final value.
  - A first purchase still held at the end, in part or in full, is worth what settlement valued that holding at,
    share for share.
  - One sold later is valued at the close of the day that settled the round (`PricedDay` of its closing snapshot),
    after `Arena::HoldingsService` restates it from the close it was bought at, as for any holding (ADR 0024). A split
    or a dividend then gets the same treatment in both results. A cash takeover pays the deal price, as its quote
    does (ADR 0016). A top-up later moves the position's priced day to its own, so a first purchase topped up is
    restated from the newest close stored for the first day instead.
  - Its exchange rate is the day's, unless the round sold it at a rate of exactly 1 although it isn't quoted in
    dollars: some pairs were traded before their currency was stored, at a price taken as dollars, and the round's
    result follows that. Production has 16 such lots, all currency pairs.
- **Settlement doesn't wait for it.** `Arena::DailyJob` queues `Arena::KeptValuesJob` on the `maintenance` lane once
  every agent had its turn; it fills every settled round still without a value. A failure leaves that round for the
  next run and is reported, and changes no result or ranking. A migration queued the job once, after the deploy, for
  the rounds settled before.
- **Only listed agents' rounds get one.** Members' private agents never do. A round whose holdings have no settled
  value (the three settled late after the outage of July to September 2026) gets none, and its page says it is left
  out of the table.
- **On a round's page**, the table of what decided it gains a column, "Return, first purchases kept": for each agent
  that traded after its first day, its return as traded above the kept one; blank for the others. A takeover's cash
  payment isn't a later trade. No third table.
- **On Claude's page**, "Did trading help?" counts the rounds on record (as the record above it) by model version, a
  round counting for the model of its first decision. Each row gives the rounds with later trades, their average
  return as traded and kept, and in how many trading did better. A version with fewer than the Arena's minimum of
  rounds with later trades (5) says "too early to tell" and stays out of the whole and the verdict: a newer model may
  trade differently.
- **How sure**: rounds that share days rise and fall together, so the verdict redraws the starting days, not the
  rounds: 2,000 draws with a fixed seed, and the range that holds 9 in 10 of the average gap. Under the minimum, too
  early to tell. "Likely, not proven" only if the range is wholly below or above zero, with all the starting days and
  with each one left out in turn, and only from 6 starting days on. With 2 or 3, the range is little more than those
  days' own gaps (−3 and −0.3 would read as likely) and leaving one out leaves one or two; 6 is a floor chosen, not
  derived, above the 5 rounds the Arena asks for. Otherwise the page says it can't be told yet, with the average gap
  and that a few starting days make the difference.

## Consequences

- On a copy of production's settled rounds on 2027-01-01, the job valued 271 rounds in about 5 seconds. The 28 that
  traded only on their first day came out at their final value to the cent. An independent recomputation, at the
  settled values and the exchange rates of each round's own trades, agreed with every round within $325 of a $100,000
  stake; the gaps come from dividends after a sale and exchange rates between a sale and the end.
- A first purchase sold later and priced by a coin's close is valued at the stored close, which can differ a little
  from the one still moving when settlement ran.
- The figure says what happened, not why, and nothing about later rounds.
