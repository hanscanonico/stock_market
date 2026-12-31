# 0053 — Each famous pattern is split at the year it was published, with fixed words for what is left

- Status: Accepted
- Date: 2026-12-31

## Context

The site has a page for most calendar patterns of the S&P 500: weekdays, the turn of the month, the halves of the
year, the year-end rally, the January barometer, the Super Bowl indicator. None says whether a pattern survived being
known. Studies of published anomalies (McLean and Pontiff, 2016; Marquering, Nisser and Valla, 2006) found that most
weaken after publication.

## Decision

- **One page, `/do-patterns-last`.** `FamousPatterns::ALL` lists nine patterns with the year a source made each known
  and a link to that source: a paper, the Stock Trader's Almanac for Yale Hirsch's two rules, an account of Leonard
  Koppett's 1978 column. A pattern whose first publication we could not confirm, such as the third year of a
  presidential term, stays off the list and the page says why.
- **The split is by calendar year.** "Before" runs from January 1953, the first year without Saturday sessions
  missing from our prices, to the end of the year of publication; "since" runs from the next January to the last
  close. A whole year keeps a paper of December from leaking a few weeks of its own sample into "since".
- **The existing rules are reused with a date range.** `Assets::WeekdaysService` and `Assets::MonthTurnsService` take
  a `to:`; the January barometer and the Super Bowl indicator read `Assets::JanuaryBarometerService`,
  `Articles::CalendarReturnsService` and `SuperBowlWinners`, the Super Bowl in Koppett's own version.
  `Assets::FamousPatternsService` holds only the four daily rules no service had: the year-end rally (on
  `SessionWindow::RALLY`), the day before a weekday without trading, a close above its 200-day average
  (`AverageGaps`) and November to April (`CalendarMonthsService::HALVES`).
- **One measure for every pattern, the extra:** the average change on the pattern's days, or in the years it called up,
  minus the average of the others. What's left is the extra since in whole percent of the extra before, on the side
  the pattern predicts. Under 25 is gone, up to 75 weaker, above still there. The verdict reads the rounded share the
  page shows, and a share within `NEAR_LIMIT` (3) points of a limit is said to be close to it and liable to change.
- **Chance is two standard errors, Welch's.** What's left beats chance when it exceeds twice
  `√(s₁²/n + s₂²/m)`, where `s₁`, `s₂` are the sample standard deviations of each group and `n`, `m` their sizes.
  One spread for both groups understated the error where the groups differ, such as the 200-day average's (by about
  40%), and let the January barometer pass. By luck alone one pattern passes about once in 44, and the page works out
  from the number of patterns how often at least one of them does (about one time in five for nine).
- **The yearly rules face "always up".** Their sentence says how many years each called right since publication
  against always saying "up", as well as the extra, since a rule that loses to "up" has little use.
- **Words come from the figures.** The headline counts the verdicts, and the sentences on stronger patterns and on
  chance list the ones that qualify, so the page follows each close in English and French. Each pattern's own page
  gets one line with its verdict and a link here. The page never says that publication caused a change.

## Consequences

- The newest December counts for the year-end rally only once January starts, and the newest session for the day
  before a holiday only once the next one is in.
- The day before a holiday includes closures that weren't holidays, such as the Wednesdays from June 12 to the end of 1968;
  the page says so.
- The yearly rules have about 50 years since publication, so their test of chance rests on a rough approximation.
- With the closes of December 30, 2026, only the Santa Claus rally beats chance, and it sits at 75% of its earlier
  extra, on the limit between weaker and still there.
