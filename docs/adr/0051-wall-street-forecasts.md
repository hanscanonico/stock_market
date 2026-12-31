# 0051 — Wall Street's forecasts are kept by hand, one sourced figure per year

- Status: Accepted
- Date: 2026-12-31

## Context

Each December the big banks publish a year-end target for the S&P 500. `/wall-street-forecasts` sets those targets
beside what the index did and beside a usual year. The figures are claims about named firms, and they come from
press articles, not from a feed: no source we can read gives them every year in one shape.

## Decision

- **`config/wall_street_forecasts.yml` holds every figure with the article it comes from:** its publisher, link and
  date. Each figure needs an article that we opened ourselves, not a search snippet. A figure that two articles give
  differently, or that no readable article confirms, is left out, and the page says so (2018, and a bank whose
  articles give different targets).
- **One figure per year: the strategists' targets taken before the year began**, always an average, from Bloomberg's
  survey with its date and number of strategists when the article gives them. For 2024 no article we could open gave
  that survey's average, so the figure is Fortune's average of the investment banks' targets, named by `banks_by`.
- **The newest year is followed bank by bank** under `outlooks:`, with each bank's first target, the one in its
  outlook. A later change goes under `revision:` with its own article: the page shows it under the bank's name, but
  counts the first target. Changes made during the year are not kept. Once a year has a survey figure, the table
  takes it over the outlook's average.
- **Changes count from the last close of the year before**, as everywhere else on the site, though the banks set
  their targets a few weeks earlier (for 2019, a month before a fall of about 9%). While that close is not stored, the newest one stands in and the page names its
  date; nothing changes by hand at the turn of the year.
- **A usual year is the average yearly change from 1950 to the year before**, from the closes we store.

## Consequences

- Two updates a year by hand: the new outlooks in December under `outlooks:`, and once the year is over, the
  survey figure under `surveys:` if a readable article gives one. `spec/models/wall_street_targets_spec.rb` rejects
  a figure without an article, or one dated after its year began.
- The share pictures (`public/share/wall_street_forecasts-*.png`) are fixed files, dated on the picture.
