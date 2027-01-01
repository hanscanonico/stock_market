# 0059 — A year's numbers come from the pages they link to

- Status: Accepted
- Date: 2026-12-31

## Context

Each yearly markets page (`/markets/2026`) opens with up to ten figures that tell the year, each beside a usual
year and linked to a page that explains it: the S&P 500 with dividends, its record closes, deepest fall, best and
worst day and days of 1% or more, the best and worst market and sector, Wall Street's forecast and Claude in the
Arena. Each figure already exists on another page. Worked out a second time, the two would drift apart.

## Decision

- **One page, one price.** The S&P 500 with and without dividends, the best and worst market and the best and worst
  sector are read from the rows the page shows (`groups`, the ranking), so in a year under way they are at current
  prices like those rows, refresh with them through `live_quotes/period_markets`, and the block says so. They match
  the asset page's yearly returns of `^SP500TR`, the sectors' yearly leaders and `WallStreetForecasts` once a year
  is over.
- **The figures that need closes come from the presenter or service of the page they link to:** `RecordHighs`,
  `YearlyFalls`, `Extremes`, `DailyMoves` and `Arena::ClaudePage`. The block names the close they count to. The best
  and worst day link to the page of that day, which shows the same change. `spec/presenters/markets/year_numbers_spec.rb`
  compares every figure with its page year by year.
- **A usual year leaves out the newest year of the data**, which can be under way, and the block names its years
  (1958–2025): the average for records, the average for days of 1% or more, as the daily moves page gives it, the
  middle year for falls, as the falls page puts it, all from 1958, the first full year of the 500-stock index. The
  return with dividends is averaged from 1989, the first full year of that index. The records page and the asset
  page of the index with dividends show no average: the block works it out over their own yearly figures. The banks
  forecast the index without dividends, so their figure stands beside that one, and a note under the block says so.
- **A figure that can't be worked out for a year is left out**, never shown empty: Claude has rounds only from
  2026, and a year without a forecast has none.
- **The closes decide, not the server's date:** a year stays "so far" until every market of the ranking and every
  sector has the year's last close: the last US session, or December 31 for a coin. Funds and commodities arrive
  more than an hour after most stocks on January 1. A market closed that day, or that stopped trading, is final once
  US stocks have a session in the next year. The year under way has no block before it reaches February.
- **The figures read what is cached**, and `MarketStatisticsPrewarmJob` warms their sources after each sync.
- **No page of its own:** the yearly page already has the address people link to.

## Consequences

- The share picture of a finished year (`public/share/year_<year>-<locale>.png`) is drawn from its live page by
  `bin/year_pictures <year>`, which refuses a year still "so far". Run it once every close of the year is in, after
  the last morning sync of January 1 (commodities, about 05:30 UTC), and commit the pictures; a year without one shares the site's picture.
- A picture is fixed once drawn, while the usual year on the page moves a little as each year ends.
