# 0066 — Famous strategies are cut in two on the month the text that gave their rule came out

- Status: Accepted
- Date: 2027-01-01

## Context

Several ready-made strategies of the site come from a book, a shareholder letter or an article. A reader wants to know
whether the rule kept working once it was known, not only how it did since June 2007, where each classic page starts.
`/alpha-arena/since-the-book` sets each strategy beside the S&P 500 before and since that text.

## Decision

- **The date is the first public text that gives the exact rule**, listed in `config/arena_books.yml` with its month
  and a link to the publisher, the paper or the letter. A strategy whose rule on the site differs from the published one
  says how on the page; one that differs in kind is left out.
- **"Since" starts from the last close before the first of the month after the text came out** (`Book#splits_on`), so
  its returns count from the first session of that month. **"Before" counts only with five years of prices or more**
  for every fund; otherwise the page says "too short to say", or that the funds came later. The two parts are measured
  from the same series, so they multiply into the whole.
- **Each strategy gets a test of its own**, stored like a classic's under the key `book_<id>`, from the first day all
  its funds have the prices its rule needs (a rotation then waits for the first of a month, as its own page does), to
  the newest close. It pays **no trading costs**, and its cash earns nothing, as in the site's other tests; the page
  says both.
- **Runs follow prices like the classics**: `ExampleBacktestsJob` queues a book's test when it is missing, older than
  the newest close, or should start on another day; `ExampleBacktestJob` runs it on the `backtests` lane behind members'
  tests, one at a time (a few seconds and under 300 MB each), then works out that test's split (`Book#renewed`), so that
  no visitor's request reads the series. `Book#first_day` is not kept on the object, since `Book.all` lives as long as the process.
- **The page waits for every book's test**, so that its counts ("none of these 8…", "2 of the 5 with five years…") are
  worked out from all of them and stay true as figures change. Each book's split is cached under its test's id and
  renewal time, so a renewal works out only its own.
- **The last column is ADR 0062's plain mix of the S&P 500 and cash that fell as much**, over the part since the text,
  with the same words and half-point rule. Its share is shown beside every strategy that fell less; the sentence that
  compares only beside one that made less than holding.
- **Each strategy's own page gets one line** with its figures since the text and a link.
- **Yearly figures are kept unrounded** until the page rounds them once to a tenth, so a table and a line never
  disagree by a rounding step.

## Dates and what was checked

| Strategy | Text | Month | Checked |
|---|---|---|---|
| Permanent portfolio | Harry Browne, *Why the Best-Laid Investment Plans Usually Go Wrong* | 1987-11 | Review of October 1987 gives the four equal parts; the funds start in 2007, so the date moves no figure |
| Swensen's portfolio | *Unconventional Success* | 2005-08 | Publisher's page |
| 2-day RSI | Connors and Alvarez, *Short Term Trading Strategies That Work* | 2008-11 | Publisher's excerpt posted in December 2008; some catalogues say 2009; the book's exact threshold was not seen |
| Ivy portfolio | Faber and Richardson, *The Ivy Portfolio* | 2009-03 | Bookseller and publisher; the authors' bonds are 10-year Treasuries, the site's the whole US bond market |
| Buffett's 90/10 | Berkshire Hathaway's letter for 2013 | 2014-03 | The letter, posted March 1, 2014 |
| All-weather portfolio | Tony Robbins, *Money: Master the Game* | 2014-11 | Publisher's catalogue; the book's simplified version of Ray Dalio's portfolio |
| Dual momentum | Gary Antonacci, *Dual Momentum Investing* | 2014-11 | Publisher's page; an earlier blog post may have given the rule, not confirmed |
| Golden butterfly | Portfolio Charts, "Catching a Golden Butterfly" | 2015-09 | The article, dated September 22, 2015 |

Faber's ten-month average (2007) is left out: the site tests a 200-day average checked each day, not his rule checked
at each month's end.

## Consequences

- The figures differ a little from each strategy's own page over the same days: that page pays costs. Portfolios that
  trade once a year stay within a few hundredths of a point a year; dual momentum and the 2-day RSI, which trade more,
  make up to about a point a year less there. The page says so.
- A new famous strategy is a line in `config/arena_books.yml` and its words in both languages; its test follows.
