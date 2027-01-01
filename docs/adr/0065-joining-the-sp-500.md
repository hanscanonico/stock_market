# 0065 — The S&P 500's members in one file, and each company it chose beside the members already in

- Status: Accepted
- Date: 2027-01-01

## Context

`/joining-the-sp-500` shows what the companies the S&P 500 chose since 2008 did the year before they joined, on the
day of the news and up to five years after. It needs the index's members on any day since 2008, which the stock
picks race (ADR 0060) also needs and which kept only the end of 2026 and the changes of 2026. STO-159 and STO-182 will
ask the same question.

## Decision

- **One file, `config/sp500.yml`, read by `Sp500`**: the members on `members_on` and every change since 2008, newest
  first, each with the first session of the change (`date`), the day of S&P's notice (`announced`, when known), who
  joined, who left, why (`size`, `bought`, `failed`, `abroad`, `spin_off`, `share_class`, `successor`) and a source.
  `Sp500.members_on(day)` undoes the changes made since `members_on` and makes those announced up to `day`, so a
  change announced and still to come lists itself as coming and counts among the members on its day.
  `members_at_end_of(year)` is what the race reads; its members, rankings and 1,000 random lists came out the same as
  with its own list.
- **Each company goes by its ticker of today**, or its last one once gone (`joined_then` and `left_then` keep the
  ticker of the day, as EchoStar joined as SATS). A gone company whose ticker another took, or that shared one with a
  company it isn't, carries the year it left: `WM.2008` is Washington Mutual, `WM` Waste Management. Seventeen gone
  companies carry a year (AGN twice, BUD, CB, CC, CEG, DD, DELL, GAS twice, GM, JCI, Q, S, SNDK, TT, WM), found by laying
  each stored price history's name and first day beside the company and the dates of its membership. A company that
  left and came back is one company. A failed company still quoted under the ticker it took after leaving goes by
  that one: First Republic (FRCB), Big Lots (BIGGQ), Fannie Mae (FNMA) and Freddie Mac (FMCC), found by matching the
  name of every company in the file against every stock stored in production. The others that failed (Lehman,
  Washington Mutual, the old General Motors, SVB and Signature Bank) aren't stored, so only those two additions are
  missing as failed. Names of companies the site doesn't price live under `names:`.
- **A rename is no change**: a company that took a new name or merged into a holding of its own stays one member,
  with no row for the switch. Candidates came from two rules: every removal whose successor joined the same day with a
  name in common, and every successor whose stored prices start years before it joined. Willis Towers Watson (WLTW, WTW
  since 2022), Discovery (DISCA, Warner Bros. Discovery since 2022; DISCK's second class left then) and Praxair (Linde
  plc since 2018, whose stored prices before then are Praxair's) are now one company each. Amcor's stored prices before
  2019 are of another company, flat for weeks: Bemis's first spell goes by `BMS`, unpriced, and its return in 2019,
  only so that Amcor could take its place, is `added_as: successor`. Kraft Heinz stays a successor: its stored prices
  start at the merger.
- **Sources**: the changes come from the public list at `github.com/fja05680/sp500`, itself checked against S&P's
  notices, crossed with Wikipedia's history of the index. Of the 444 changes made, 302 have their date confirmed by the
  text of one of S&P's own notices (press releases and the PDFs of its index announcements, 486 read), and their
  notice day is that notice's; 2 more were announced by S&P with the date to come (Lam Research's date agrees in both lists; PVH's rests on
  the trading volume, a day before Wikipedia's). Of the
  others, 78 have the same date in both lists, or Wikipedia's last close before it; 8 differ by a few days; 57 rest on
  the first list alone, 27 of them with no notice found, dated from the list it started from or from the trading volume
  of the day. A notice day on a weekend or Christmas Day can't be S&P's: six came from articles published after the
  notice and now take the Friday those articles name, and Owens-Illinois (December 2008) has no notice day left. 68
  changes have no notice day, and the list shows a dash for their day of the news. A spec holds the file to 498 to 502 companies on every day (up to 507 lines, with second share classes
  and the day a spin-off sits in the index beside its parent).
- **The clock starts at the last close before the change takes effect**, the first price an index fund could pay. The
  year before ends there; the day of the news runs from the close of S&P's notice day to the next session. A month or
  a year is counted in calendar time, to the last close on or before the same date, and counts only once that date
  has come. Stored closes take in dividends, for the stocks as for SPY, the index's stand-in.
- **Only the companies the index chose count**: not the companies a member spun off, or split off by an exchange offer
  after listing part of them (Zoetis, Synchrony and Kenvue, under one rule), which the index took in from their parent,
  often days after their first trade; nor second share classes, nor a company that took a member's place by merging
  with it (`added_as`). A chosen company
  with no close at its start is missing, with the reason its later leaving gives.
- **The members already in**: for each new member and period, the companies in the index at the same last close
  (the one leaving in, the one joining out) priced here at both ends. The line is each new member's window weighted
  the same: the mean of the windows' shares that rose and that beat SPY, and the median of their median growths. A
  Python script that rebuilds the membership from the file and reads exported closes gives the same windows, counts
  and shares as the app, addition by addition.
- **Beside the members that had risen as much**: the new members had risen far more than most members in the year
  before, so the page also sets each one beside the members already in whose rise over that year stood within 10
  places in 100 of its own, ranked among all the members priced on the three days (`Sp500Joins::AlikeService`), over
  its year after. Size isn't matched: new members are among the index's smallest, and company sizes aren't stored.
  At the end of 2026, 41% of 247 new members beat SPY over the year after, against 48% of all the members already in
  (range of the gap −11 to −1 points) and 46% of those that had risen as much (range −9 to 0). The Python script gives
  the same shares, and −9.4 to +0.2 for the last range with its own draws. The answer's words follow rules fixed
  before the figures: the share of those that had risen as much explains all of the gap at or below the new members'
  share, none of it at or above that of all the members, part of it in between, all in whole points as shown
  (`IndexPage#alike_explains`). Chance alone could account for what is left when the last range holds 0, for most of
  it when an end rounds to 0, and is unlikely to when it lies to one side (`IndexPage#alike_chance`).
- **The year before has its own ordinary case**: the same line over that year, since a company is chosen because it
  grew.
- **Additions cluster on the same days**, a few at each quarter's rebalancing, so the page draws the gap between the
  two lines' shares again day by day rather than stock by stock, 1,000 times with a fixed seed, and gives the middle
  90%.
- `Sp500CheckJob` alerts once the newest change is four months old: S&P changes the index at least each quarter.
  A spec can't hold that, since a red suite on some coming date would block every deploy. The race can't wait four
  months, so from January 2 to 15 `StockPicksRaceCheckJob` alerts while `members_on` is older than the end of the year
  just over, as it did for its own list.

## Consequences

- Each change S&P announces goes in the file with its notice; the page and the race follow by themselves.
- About a hundred members of each window had no prices here by the end of 2026 (companies since bought or failed),
  so the members already in miss the same kinds of companies as the new ones; which way that leans can't be known.
- Companies that left for their size and still trade could be added to `config/symbols`, which would shrink what is
  missing.
