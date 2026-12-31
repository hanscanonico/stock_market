# 0059 — A year's numbers come from the pages they link to

- Status: Accepted
- Date: 2026-12-31

## Context

Each yearly markets page (`/markets/2026`) opens with up to ten figures that tell the year, each beside a usual
year and linked to a page that explains it: the S&P 500 with dividends, its record closes, deepest fall, best and
worst day and days of 1% or more, the best and worst market and sector, Wall Street's forecast and Claude in the
Arena. Each figure already exists on another page. Worked out a second time, the two would drift apart.

## Decision

- **`Markets::YearNumbers` takes every figure from the presenter or service of the page it links to:** the asset
  page's yearly returns of `^SP500TR`, `RecordHighs`, `YearlyFalls`, `Extremes`, `DailyMoves`, the sectors' yearly
  leaders, `WallStreetForecasts` and `Arena::ClaudePage`. The best and worst market come from the ranking on the same
  page, at the closes. The best and worst day link to the page of that day, which shows the same change.
  `spec/presenters/markets/year_numbers_spec.rb` compares them year by year.
- **A usual year is the one the linked page uses**, and the block says which: the average since 1958 (the first full
  year of the 500-stock index) for records and daily moves, the middle year since 1958 for falls, the average since
  1989, the first full year of the index with dividends, for its return. The banks forecast the index without
  dividends, so their figure stands beside that one, and a note under the block says so.
- **A figure that can't be worked out for a year is left out**, never shown empty: Claude has rounds only from
  2026, and a year without a forecast has none.
- **The closes decide, not the server's date:** the block counts US sessions to the newest close of US stocks and
  names it. A year stays "so far" until most stocks have its last session, as the page's title does. The year under
  way has no block before it reaches February. A sector fund whose last close of the year comes after the stocks'
  takes the page's own closes until it arrives.
- **The figures read what is cached**, and `MarketStatisticsPrewarmJob` warms their sources after each sync.
- **No page of its own:** the yearly page already has the address people link to.

## Consequences

- The share picture of a finished year (`public/share/year_<year>-<locale>.png`) is drawn from its live page by
  `bin/year_pictures <year>`, which refuses a year still "so far". Run it once every close of the year is in, after
  the morning syncs of January 1, and commit the pictures; a year without one shares the site's picture.
- A picture is fixed once drawn, while the usual year on the page moves a little as each year ends.
