# 0060 — The stock picks race: dated lists by hand, every other line by a rule

- Status: Accepted
- Date: 2027-01-01

## Context

`/stock-picks-race/<year>` follows the stock lists that magazines and writers publish for a year, from Barron's to
ChatGPT's answer to a news site, beside the S&P 500, last year's winners and losers, simple rules and Claude's
year-long agents. A fair race needs everything fixed before the year begins: the lists are dated articles, and every
other line must follow from the closes of the year before, which the app stores hours after the last session.

## Decision

- **`config/stock_picks_races.yml` holds the lists**, each with its article's link and date, the publisher, the
  author when there is one, the AI that chose it when one did (`chosen_by`, read by STO-178 too), and where we read
  it when we couldn't read the article's own page (`read_at`). A list we could not read in full is left out, and
  only names, the date and the link are shown, with where we read them when the article was reprinted or behind a
  paywall, and the share class we chose when the articles name none (`assumed`) or two (`of_two`). `races:` names
  each year's lists.
- **Every line is bought at the last close of the year before and held**: equal parts unless the article gave
  amounts, dividends included through the stored closes, no costs. A company bought for cash counts at the deal's
  price from its closing day (ADR 0016); one that stops trading, at its last close; a stock in another currency,
  in dollars at each day's rate. The S&P 500 is SPY, never `^GSPC`, which leaves dividends out.
- **Rules work themselves out from the closes**: the S&P 500's ten best and ten worst members of the year before,
  the best and worst of the eleven sector funds, 60% SPY and 40% AGG, and the Dogs of the Dow as their own page
  counts them (ADR 0050). The site doesn't know the index's members, so the file holds them at the end of 2026, from
  a dated Wikipedia revision, with the changes of 2026 that rebuild those of 2025.
- **Nothing is settled on part of a close.** The rules rank at the year's last session, and the year is called final,
  only once every symbol the race holds or ranks (the lists, the members, the Dogs, the funds) has that session's
  close; until then the page says "provisional" or "so far". Many stocks get their close only the next night, and the
  funds in a sync of their own, whose end also refreshes the cached race. A symbol more than five days behind has
  stopped trading, and once the next year has had a session nothing waits any more, as on the yearly pages.
- **One late stock holds back only its own list.** The race stands at SPY's newest session once more than half the
  lists have every stock still trading at it. A list or a rule with a stock behind counts it at its last close, and
  one with a stock not priced yet waits; the ranking names both. Such a stock still keeps the year from being called final.
- **Claude's line is its own page's figure**: the year-long round of each Claude agent that opens in the year's first
  week (the first session can be January 4) and ends on December 31, at its last turn, or once settled the round's result. The agents trade and pay costs; the page says so.
- **Luck is measured with one draw**: 1,000 lists of ten members of the S&P 500 at the start of the year, drawn with
  the year as the seed from the members priced at the start. As prices move only the results change. Each line
  gets the share of them it beats, and the page gives the 5% to 95% range in the same size as the results.
- **One date for every line**: the newest session that every stock of the year's lists has closed, so that a
  close that comes late (an over-the-counter share) holds the race at the day before rather than mixing two days.
- **`/stock-picks-race` shows the current year** and is its canonical address; each other year has its own. Without
  lists for the new year it keeps showing the last race, final.
- **Colours**: the lists are solid, the rules dashed in the lists' colours plus one, Claude's agents dotted in their
  Arena colours. No two of these nine colours come within 9 (CIEDE2000) with protanopia, deuteranopia or tritanopia
  simulated, on the light paper and through the dark theme's inverted canvas, and each stands at 3:1 on both papers.

## Consequences

- Each December, the coming year needs its lists under `lists:` and `races:`; once the year is over, the members at
  its end with its changes under `sp500:`, until STO-177 gives the site the index's members. `StockPicksRaceCheckJob`
  asks for the lists every day from December 15, as they come out during the month, and for the members from
  January 2 to 15.
- Members not priced here (two in 2025, bought during 2026) are left out of the rankings and the draws.
- While the Dogs' page and the race stand at different closes, for the hours a late close takes, their figures
  differ; at the same close they are equal (`spec/presenters/stock_picks_races/show_page_spec.rb`).
- The share pictures (`public/share/stock_picks_race-*.png`) are fixed files, dated on the picture.
