# 0071 — The stock lists AIs gave the press, each from the first close after its article

- Status: Accepted
- Date: 2027-01-01

## Context

"I asked ChatGPT for five stocks" is a kind of article of its own since 2023, and nobody goes back to check.
`/chatgpt-stock-picks` keeps score of every such list, beside the S&P 500 and the Nasdaq 100, for the question people
have before they reach Claude's own record in the Arena: has an AI ever been any good at this?

## Decision

- **One file, `config/ai_stock_picks.yml`, read by `AiStockPicks`**: each list with its publisher, author, the AI and
  its version when the article names one, the day the article came out, its link (and a second one when the list goes
  on in another article), a few words on what was asked in both languages, and its stocks or the amounts the AI gave.
  A list counts if its article is public, dated and says an AI chose the stocks; every one found goes in and none
  leaves. The two lists the stock picks race follows are read from `config/stock_picks_races.yml` (`race: true`).
- **Each list was checked against its article**: the date against the page's publication time (the WordPress APIs of
  Finbold, Finder and InvestorPlace, the bylines of Insider Monkey and MoneyLion), the stocks and the amounts against
  the text. Finder UK's page came out on May 2, 2023, though Finder counts its fund from March 3: the list starts after
  the article (`own_start` says so on the page). Where the article wrote another ticker for the stock we count (Block's
  old SQ, Berkshire's A shares, Finder's typos AVG and ELI) the page says so (`named_as`), as it does for the share class
  chosen where the article names none or two (`assumed`, `of_two`).
- **Bought at the close of the first session after the day the article came out**, whatever its hour, so never before
  it could be read; a weekend or a holiday moves it to the next session. In equal parts unless the AI gave amounts or
  shares, then left alone; stored closes take in dividends. A stock without a close on that session isn't priced, and
  the list is counted with the others, which the page names. A company bought for cash counts at the deal's price from
  its closing day (ADR 0016); one that stops trading, at its last close.
- **Beside SPY and QQQ over the same sessions, always both**: the S&P 500 alone would flatter the lists, which hold the
  large technology stocks the Nasdaq 100 holds.
- **Periods of 6 months, 1 year and 2 years**, in calendar months to the last session on or before the date, counted once
  that date has come, and until the newest session.
- **The answer has three parts, with words fixed before the figures**: the first year of the lists at least a year old
  against the S&P 500; until now against the Nasdaq 100, with the stock on the most lists; and the lists without a first
  year yet, whether a smaller share of them is ahead of the S&P 500 than of the older ones after a year. Two averages
  are called level when they stand two whole points apart or fewer as shown (`IndexPage.standing`), ahead or behind
  otherwise.
- **Chance beside it**: for each list, 1,000 random lists of as many stocks as it has priced, drawn from the members of
  the S&P 500 on the day its article came out (`Sp500.members_on`, ADR 0065) priced on its first session, in equal parts,
  to the newest session, with the list's key as seed (`StockPicksRaces::Draws`, which takes the size). Members gone
  since and not stored here are left out, as in the race.
- **Fourteen stocks weren't priced here.** Thirteen still trade and are added to `config/symbols/stock.yml` with
  `arena: by_name` (ADR 0022), so no strategy picks them unasked; the daily sync fetches their history. Sealed Air,
  bought for cash on April 9, 2026, no longer trades and has no stored closes: its deal goes in `takeovers.yml` like any
  other, its name comes from `config/sp500.yml`, and its list names it with the day of the deal, unpriced. A stock of a
  list taken over later says so beside its figure, counted at the deal's price.

## Consequences

- A new list is one entry in the file, with `checked_on` moved to the day we last looked; the page follows by itself.
- The page names no site it couldn't read: it says the list of lists isn't complete, with the day we last looked.
- Until the thirteen new stocks have their history, their lists are counted without them, as the page says.
- The share pictures (`public/share/ai_stock_picks-*.png`) are fixed files, dated on the picture.
