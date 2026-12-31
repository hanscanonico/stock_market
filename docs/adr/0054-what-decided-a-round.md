# 0054 — What decided an Arena round, from purchases that add up to its result

- Status: Accepted
- Date: 2026-12-31

## Context

A finished round's page said who won, not why. One purchase often decides a round: in December's monthly round,
Fortinet made both Claude Opus and Claude Sonnet more than their whole gain. To say so, an agent's purchases have to
add up to its result, and they didn't: settlement values what an agent still holds without booking a sale
([ADR 0003](0003-arena-execution-settlement.md)), so `arena_trades` holds only part of the money.

Revaluing those holdings later doesn't give back what settlement saw. Of the 274 rounds settled from July to
December 2026, 234 came out more than 50 cents away:

- Before 2026-11-23, a run carried the next day's date and traded at the closes of the day before
  (`Arena::PricedDay`).
- A coin's close of the run's day was still moving when the run settled the round.
- Some foreign exchange pairs were bought before their currency was stored, at a price taken as dollars.
- Dividends and corrections from the source rescale stored closes since ([ADR 0009](0009-stored-bars-follow-the-source.md)).

## Decision

- **Settlement keeps what each holding was worth**: `arena_positions.settled_usd_value`, the USD value of its mark,
  written under the round lock with the final value. A purchase's result is then the cash of its trades (purchases at
  cost, sales net of fees, cash takeovers at their deal price) plus the settled value of what is left. Splits change no
  cash, so they need nothing. The results of an agent's purchases add up to its final value less its stake, to the
  cent of each holding's rounding.
- **A purchase is everything an agent did in one asset during the round**: buying it again after a sale, adding to it
  or selling part of it all count for that one asset. Its result includes its own costs.
- **"Without its best purchase"** is the return the agent would have had if the money of its best purchase had stayed
  in cash: its final value less that purchase's result. The other trades are kept as they were. There is none when
  its best purchase lost money.
- **Costs** are the round's `fees_paid` as a share of its stake.
- **The sentence above the standings** is built from the winner's facts: one purchase decided the round when its
  best made more than its whole gain; otherwise the best purchase's share of the gain; for a winner that lost, its
  worst purchase. It adds which other agents had the same best purchase, and the round's costliest purchase.
- **Rounds settled before this change get their values once** (`Arena::SettledValuesJob`, queued by the migration
  that ships it). Each holding is valued at the price the settling run traded it at, from any trade in the same asset
  on that day, a purchase before a sale since a sale can be at a limit; otherwise at the close of the day that run
  used (`PricedDay`). It keeps the exchange rate it was bought at. The values are then scaled together to what the
  round settled at, so only their total is exact.
- **A round that the stored data puts more than 1% of its stake away keeps no values**, rather than wrong ones. Its
  agent is left out of the page's table, and the sentence is left out if it won.

## Consequences

- On 2026-12-31, against a copy of the production data: of the 274 rounds, 165 came within $1 of their settled
  value before scaling, 232 within $100 and 271 within $1,000. Three were left without values: Breakout Hunter and
  Crypto Degen in the week to 2026-07-12, and Crypto Degen in the month to 2026-07-31, all settled after the outage
  of July to September. Every other round adds up to within 25 cents, the drift of each trade's rounding of its cash.
- For a backfilled round, the split between holdings is approximate: up to 1% of the stake can sit on the wrong
  holding. Finished rounds no longer change with the stored bars, as their final value already didn't.
- A new figure about a round's purchases reads `Arena::RoundPurchases`, never the trades alone.

## Step 2: Claude's letters on a monthly round

### Decision

- **The site writes every figure, and Claude only its reasons and its mistakes.** A first design let the model write
  the whole letter and checked its figures: of 80 wrong letters a reviewer wrote, 51 passed, and true ones were
  refused, because a figure's sign, owner and rounding hide in the words around it. So the page's sentences that
  hold a figure (its return beside the S&P 500's, its best and worst purchase, its return without the best one) come
  from `Arena::LetterFacts`, kept with the letter, in both languages. The model writes two short passages, in English
  and in French in the same reply: why it bought its best and its worst purchase, retold from the reasons it gave at
  the time, and what it got wrong. On the page they sit in a box headed "Claude Opus 5.6, in its own words".
- **What it is told.** Its name, the month, and for each of its two purchases the name, whether it made or lost
  money, whether it still held it at the end, and its stated reasons (`arena_decisions.picks`) with their numbers
  taken out (`Arena::LetterPrompt.without_numbers`). No figure of the round. The prompt is the same for the three
  models, and so is the effort. A round without any purchase gets no letter.
- **What the check refuses** (`Arena::LetterCheck`), in any of the four passages: a digit; a number in words,
  fractions and "percent" included, but not "one", "un", "une", "first" or a hyphenated "near-zero"; a rank ("finished
  first", "won the round", "fini premier"); the future ("'ll", "will", "going forward", "from now on", "à l'avenir",
  "désormais", "je vais", and French futures by their endings, common lookalikes such as "vrai" or "environs" let
  through); advice ("you", "readers", "I should" without "have", "il faut", an imperative opening a sentence); the
  S&P 500 or an index, unless a purchase's name or its reasons hold it, and beating or trailing it or the market; the
  name of an asset or house agent other than its two purchases, unless its reasons hold it; a cause or piece of news
  from a word list (earnings, results, Fed, tariffs, recall, the market said to have moved...) that its reasons don't
  give, "taking profits" excepted; in what it got wrong, a purchase that lost said to have gained, or the reverse
  ("Generac rose"); a passage in the other language (it holds more of that language's common words); markup; and a
  passage under 5 or over 100 words.
- **What it lets through on purpose**: a number word or a rank that counts no result ("two analysts", "three days
  left"), or that its stated reasons hold with the word after it ("the weakest of the five", "ranked sixth"), since
  those retell its own reasoning. Retold as they stand, the reasons the Claude agents gave up to the end of December
  are now refused almost never (one, for "won't"), against about one in eight before this rule and the narrower lists.
- **Refused twice**, the words are asked for once more with the reasons; refused again, the month keeps the site's
  sentences and says only that Claude's words are missing, which is true whatever kept them out. A month is never
  lost.
- **Never paid for twice.** The `arena_letters` row, unique by round, is made before the first request, and counts
  requests and tokens. A rerun asks nothing for a letter written, refused, or being written. A letter has at most
  six requests in all.
  - A 429, a 5xx (529 included), a timeout or a lost connection before any reply leaves the letter `waiting`: the
    next daily runs ask again for 4 days, then give up as for a refusal. After a paid reply, it is refused.
  - A row left `writing` by a run that died is taken back if its first request never left (`requests` 0) or if,
    after an hour, nothing was billed; with tokens, it is given up. Either way the job reports it to Sentry.
  - An account failure before any reply removes the row, so that a later day asks again.
- **Months before**: only rounds that end from 2026-12-31 on get a letter. Letters are at
  `/alpha-arena/letters/<month>`, titled "Claude's letters for December 2026", linked from the month's round page.
  No email, no post anywhere, no human review.

### What the check cannot catch

Of 66 wrong passages adapted from the reviewer's attacks (`spec/models/arena/letter_check_spec.rb`), 4 pass, all
claims that are false without breaking a rule: "overall I lost money" for a month that gained, "I sold Fortinet early"
for a stock it held, a cause from no list ("cybersecurity budgets were rising"), and "a sure thing". The outcome rule
reads only a purchase's name followed by its verb, in what it got wrong: "my best purchase fell" or a gain told in the
reasons passage passes. The box says the words are Claude's own; nothing checks that they are true. A company written
in lower case, or a name at the start of a sentence that is also a word ("Target"), passes too.
