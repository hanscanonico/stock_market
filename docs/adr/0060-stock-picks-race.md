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
  only names, the date and the link are shown. `races:` names the lists in each year's race.
- **Every line is bought at the last close of the year before and held**: equal parts unless the article gave
  amounts, dividends included through the stored closes, no costs. A company bought for cash counts at the deal's
  price from its closing day (ADR 0016); one that stops trading, at its last close; a stock in another currency,
  in dollars at each day's rate. The S&P 500 is SPY, never `^GSPC`, which leaves dividends out.
- **Rules work themselves out from the closes**: the S&P 500's ten best and ten worst members of the year before,
  the best and worst of the eleven sector funds, 60% SPY and 40% AGG, and the Dogs of the Dow as their own page
  counts them (ADR 0050). The site doesn't know the index's members, so the file holds them at the end of 2026, from
  a dated Wikipedia revision, with the changes of 2026 that rebuild those of 2025. Until the year's last close is
  stored, the rules rank at the newest one and the page says they are provisional; once stored, they settle, with
  no step after deploy.
- **Claude's line is its own page's figure**: the round of each year-long Claude agent that starts on January 1,
  at its last turn, or once settled the round's result. The agents trade and pay costs; the page says so.
- **Luck is measured with one draw**: 1,000 lists of ten members of the S&P 500 at the start of the year, drawn with
  the year as the seed from the members priced at the start. As prices move only the results change. Each line
  gets the share of them it beats, and the page gives the 5% to 95% range in the same size as the results.
- **One date for every line**: the newest session that every stock of the year's lists has closed, so that a
  close that comes late (an over-the-counter share) holds the race at the day before rather than mixing two days.
- **`/stock-picks-race` shows the current year** and is its canonical address; each other year has its own.

## Consequences

- Each December, the coming year needs its lists under `lists:` and `races:`, and the members at the year's end
  with the year's changes under `sp500:`, until STO-177 gives the site the index's members.
  `spec/models/stock_picks_races_spec.rb` fails from December 15 when the coming race is missing.
- Members not priced here (two in 2025, bought during 2026) are left out of the rankings and the draws.
- While the Dogs' page and the race stand at different closes, for the hours a late close takes, their figures
  differ; at the same close they are equal (`spec/presenters/stock_picks_races/show_page_spec.rb`).
- The share pictures (`public/share/stock_picks_race-*.png`) are fixed files, dated on the picture.
