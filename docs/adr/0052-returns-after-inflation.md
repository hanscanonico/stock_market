# 0052 — Returns after inflation come from the BLS, fetched each day, and stand beside the returns as quoted

- Status: Accepted
- Date: 2026-12-31

## Context

The holding periods page and the what-if calculator said that inflation was not deducted, and left the reader to guess
what it changed. Over long periods it changes more than anything else on those pages.

## Decision

- **The source is the US consumer price index of the Bureau of Labor Statistics**: CPI-U, all items, US city average,
  not seasonally adjusted (series `CUUR0000SA0`), the one the BLS headlines. Its figures are public and need no key.
  Its terms ask for the date the data was read and for this sentence, which both pages show in both languages:
  "BLS.gov cannot vouch for the data or analyses derived from these data after the data have been retrieved from
  BLS.gov." The French page quotes it in English and says what it means.
- **The levels are stored in `consumer_prices`**, one row a month, from January 1927. `ConsumerPricesRefreshJob` runs
  each day at 14:10 UTC, after the 08:30 release in New York. It asks nothing once the month before is stored, so it
  makes one request a day only while a month is due. An empty table is filled ten years a request, from 1927, by the
  same job: no step after a deploy. Without a key the API answers 25 requests a day from one address, which
  other machines on the same network can use up, so a refusal is logged and tried again the next day.
- **The answer's `status` is read before anything is stored.** Past the daily limit the API answers 200 with
  `REQUEST_NOT_PROCESSED` and no data.
- **An alert goes off once no new month has come for two months**, counted from the day the newest one was stored: a
  month normally comes about a month after the one before.
- **A month that was never published takes the level of the month before**, and the page that uses it says so. October
  2025 is one: the shutdown stopped its collection, and the BLS answers `-` for it. Nothing is guessed after the last
  month published: the holding periods after inflation stop there, and the calculator counts the amounts of later
  months as they are, says so, and names the month of its dollars.
- **Each close is divided by the level of its month.** The index is an average over the month and the close is that of
  its last day, as in the usual long series of real returns.
- **Both figures are shown, never the one after inflation alone**: a column beside "Ended in a loss", a line under the
  calculator's result, two rows in its comparison. A switch would hide one, and few readers touch one.
- **The index follows the currency of the asset** (`PriceIndex::SERIES`), or on the holding periods page that of
  each index, written beside it in `HoldingPeriods::IndexPage::STUDIES`. Only the dollar has one, so the CAC 40 and the
  amounts in euros or any other currency get no figure after inflation, and the page says that none is stored for their
  currency. An asset without a currency gets none either, rather than the dollar's.
- **The figures as quoted don't change**: their cache keys and their code are those of before.

## Consequences

- Another currency needs its own official series, its key in `PriceIndex::SERIES` and a fetch of its own. Eurostat's
  HICP is the first candidate for the euro.
- Other pages can read `PriceIndex` and `Investments::AfterInflation` once they want figures after inflation.
