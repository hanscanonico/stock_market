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
  for every fund; otherwise the page says "too short to say", or that the funds came later. **"Since" counts only from
  a year of closes after that** (`BookSplit::SINCE_YEARS`); otherwise the page says "too recent to say", leaves the
  strategy out of its counts since the texts and gives its own page no line. A text dated at or after the last close
  is one such case, and must never break the page, the strategy's own page or the job. The two parts are measured
  from the same series, so they multiply into the whole.
- **Each strategy gets a test of its own**, stored like a classic's under the key `book_<id>`, from the first day all
  its funds have the prices its rule needs (a rotation then waits for the first of a month, as its own page does), to
  the newest close. It pays **no trading costs**. The mix's cash earns nothing, as in the site's other tests; none of
  the seven keeps money waiting outside the market, and a fund of Treasury bills or short-term bonds held as part of a
  portfolio (the permanent portfolio, the 90/10, the golden butterfly) earns what it earned. The page says both beside
  the table.
- **Runs follow prices like the classics**: `ExampleBacktestsJob` queues a book's test when it is missing, older than
  the newest close, or should start on another day; `ExampleBacktestJob` runs it on the `backtests` lane behind members'
  tests, one at a time (a few seconds and under 300 MB each), then works out that test's split (`Book#renewed`), so that
  no visitor's request reads the series. `Book#first_day` is not kept on the object, since `Book.all` lives as long as the process.
- **The page waits for every book's test**, so that its counts ("none of these 7…", "2 of the 4 with five years…") are
  worked out from all of them and stay true as figures change. Each book's split is cached under its test's id and
  renewal time, so a renewal works out only its own.
- **The last column is ADR 0062's plain mix of the S&P 500 and cash that fell as much**, over the part since the text,
  with the same words and half-point rule. Its share is shown beside every strategy that fell less; the sentence that
  compares only beside one that made less than holding.
- **Each strategy's own page gets one line** with its figures since the text, "before costs" since that page counts
  them, and a link.
- **Each row says how sure its date is**, in plain words, and what would move if it were wrong.
- **Yearly figures are kept unrounded** until the page rounds them once to a tenth, so a table and a line never
  disagree by a rounding step.

## Dates and what was checked

| Strategy | Text | Month | Checked |
|---|---|---|---|
| Permanent portfolio | Harry Browne, *Why the Best-Laid Investment Plans Usually Go Wrong* | 1987-11 | Published November 10, 1987; the Kirkus review says it divides money "about equally" among stocks, bonds, gold and cash. The funds start in 2007, so the date moves no figure |
| Swensen's portfolio | *Unconventional Success* | 2005-08 | Publisher's page |
| Ivy portfolio | Mebane Faber, "A Quantitative Approach to Tactical Asset Allocation" | 2006-05 | The headers of the paper's later versions (SSRN 962461) date its first one May 2006. The oldest version opened, of July 2006, gives the equal mix of five parts, with 10-year Treasuries as its bonds, as the benchmark of its timing rule; it rebalances that mix monthly and says yearly gives near identical results. *The Ivy Portfolio* (2009) took it up. The funds start in 2007, so any date before then moves no figure |
| Buffett's 90/10 | Berkshire Hathaway's letter for 2013 | 2014-03 | The letter, posted March 1, 2014 |
| All-weather portfolio | Tony Robbins, *Money: Master the Game* | 2014-11 | Publisher's catalogue; the book's simplified version of Ray Dalio's portfolio |
| Dual momentum | Gary Antonacci, *Dual Momentum Investing* | 2014-11 | Publisher's page. Less sure: a blog post earlier in 2014 may give the rule. His paper of April 2012 gives a close rule (MSCI US against a foreign index that includes emerging markets, 12 months, Treasury bills as the hurdle and the refuge), not the site's bond refuge. Dated April 2012, it stays ahead before (about 11.0% against 5.8% a year) and behind since (9.1% against 13.9%) |
| Golden butterfly | Portfolio Charts, "Catching a Golden Butterfly" | 2015-09 | The article, dated September 22, 2015; its stocks are Large Cap Blend, the site's the whole US market |

Faber's ten-month average (2007) is left out: the site tests a 200-day average checked each day, not his rule checked
at each month's end.

The 2-day RSI is left out with the same strictness. The site tests an RSI under 10 above the 200-day average, out
on a close above the 5-day average. The book is dated November 2008, but no text of its time that we could open gives
that exact rule: secondary accounts disagree on the threshold (5 or 10) and on the exit, and its result before the
book turns on the threshold, the month and whether waiting cash earns interest.

## Consequences

- The figures differ a little from each strategy's own page over the same days: that page pays costs. Portfolios that
  trade once a year stay within a few hundredths of a point a year; dual momentum, which trades more, makes about a
  fifth of a point a year less there (7.20% against 7.42% from June 2007). The page says so.
- `config/arena_books.yml` names only classic portfolios and rotations; a single-asset example would need a text
  that gives its exact rule first.
- A new famous strategy is a line in `config/arena_books.yml` and its words in both languages; its test follows.
