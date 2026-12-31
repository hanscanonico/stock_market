# 0055 — The names a decision was offered are kept in their own rows

- Status: Accepted
- Date: 2026-12-31

## Context

Claude's page shows which house analysts' lists the models take their new names from, and what the names on each
list did four weeks later (STO-133). Each decision already stores the shortlist it saw in `input_payload`
(ADR 0005), but a payload weighs about 11 kB, and the house agents add 18 a day. Counting them in SQL took
300 to 400 ms per query on production after two months, and grows with every decision.

## Decision

- **`arena_offers` holds one row per succeeded decision and name it didn't hold yet:** the asset, the house analysts
  that offered it by registry key, and whether the decision ranked it among its first `top_n`. Held names are left
  out: a model always sees them.
- **`Arena::DailyJob` writes them after the decisions,** through `Arena::OfferRecordingService`, for every succeeded
  house decision still without offers: a failure there never loses a decision that was paid for, and the next run
  fills the gap. A migration filled them in for the decisions made before. Members' agents get none.
- **"Chosen" is not "bought".** A holding stays until it falls past `top_n` plus the round's hysteresis band, so a
  new name among the first five may find no place. Pages say "among its first five"; purchases come from the ledger.
- **The payload stays the record.** The rows are derived from it and can be rebuilt from it.

## Consequences

- The page reads a few hundred small rows a day instead of the payloads, and caches each count until the next
  decision or, for what the names did next, the next close of the S&P 500.
- A label renamed in `Arena::StrategyRegistry` doesn't split an analyst's history: rows carry the key.
- Members' decisions (an owner's assistant, ADR 0036) have no offers: public pages never show them.
- What the names did next counts a company bought out for cash at the deal's price held to day 28, as the Arena pays
  its holders (ADR 0016). A name with no close in the last week of the four and no known deal is left out and counted.
- The page's figures cover the versions with 30 decisions or more, each apart, and name the versions playing now that
  have fewer as too new to tell: a newer model may choose differently.
