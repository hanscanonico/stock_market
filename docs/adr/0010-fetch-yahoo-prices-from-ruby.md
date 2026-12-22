# 0010 — Fetch Yahoo prices from Ruby

- Status: Accepted
- Date: 2026-11-07
- In effect for every symbol. The rollout ended on 2026-11-21: the `yahoo_ruby_client` feature (ADR 0011)
  stood at 100% from 2026-11-08, and after 13 clean nights STO-99 removed yfinance, Python,
  `PriceSources::RolloutService` and `yahoo:compare`. `PriceSources::YahooService` is the sync's only
  price source, and going back takes a revert and a deploy. The alert on a failing source was
  removed on 2026-12-22: with one source, it only repeated the alert on failing runs. The rest reads as
  decided on 2026-11-07; the `asset_data.py` rules it names now live in `PriceSources::YahooChartRowsService`.

## Context

Prices come from yfinance 1.7.0, run per asset as a Python subprocess (`asset_data.py`, behind
`PriceSources::YfinanceService`). That carries a second runtime (Python, pandas, curl_cffi) for one
endpoint, a version the image let float until STO-76 pinned it, and an outage check that reads
yfinance's exception text (ADR 0001).

Yahoo filters on the TLS fingerprint. On 2026-11-07 Ruby's `Net::HTTP`, python-requests and curl with a
Chrome User-Agent got 429, while curl_cffi impersonating Chrome got 200. The chart endpoint needs no
cookie or crumb.

## Decision

- **Transport.** `PriceSources::ImpersonatedHttpService` is the only code that loads `ethon-impersonate`,
  libcurl-impersonate presenting Chrome 142. The gem is `require: false`, so the native library loads on
  the first request, never at boot. The service refuses any request under `RAILS_ENV=test`, waits 10 s to
  connect and 60 s per request, and decodes gzip, brotli and zstd. `CURL_IMPERSONATE_LIBRARY` points the
  gem at a newer curl-impersonate if Yahoo outpaces the bundled 1.3.0.
- **One request per asset**, without cookie or crumb: daily bars of `/v8/finance/chart/{symbol}` with
  dividends and splits. A full history starts where yfinance's `period="max"` does, 3,122,064,000 seconds
  back. A since window opens a day early, before midnight in any exchange's zone.
- **The rows are yfinance's.** `PriceSources::YahooChartRowsService` turns a chart into the rows
  `asset_data.py` stores from yfinance 1.7.0's `history(auto_adjust=True)`, step for step: open, high and
  low scaled by the adjusted close over the close, the close replaced by the adjusted close; bars dated by
  session in the exchange's zone, a bar stamped 22:00 or 23:00 moved to the next midnight; each event on
  the bar dated on or before it, or on a priceless row of its own past the last bar; Yahoo's doubled last
  day collapsed to its later row; bars without data dropped. Then `asset_data.py`'s rules (ADR 0009):
  finished sessions only, minor units divided by 100, the currency from the source.
- **Errors by HTTP status.**

  | Yahoo answers | Outcome |
  |---|---|
  | 404 with "No data found" | `NoDataError` |
  | 200 with no finished bar in the window | `NoDataError` if `^GSPC` has bars in its last 5 days, otherwise `FetchError` |
  | Anything else: 429, 403, 5xx, a timeout, a connection error, an unreadable body, a 404 without Yahoo's text | `FetchError`, retried |

  No bars means no bar with any data: a window of empty bars takes the `^GSPC` check, where yfinance's
  empty frame was a fetch failure. So does a window holding only the session still trading, since a retry
  seconds later finds it still open (STO-106: CT=F after Yahoo lost its daily history). The alert on
  scheduled runs with more than 20% of their assets failed stays the backstop against a mass
  misclassification.
- **Fixtures.** The specs replay Yahoo's answers recorded by `bin/rails yahoo:record_fixtures`, and no
  spec can reach Yahoo.
- **Rollout.** `PriceSources::RolloutService`, the sync's price source, sends each symbol the
  `yahoo_ruby_client` feature covers to this adapter and every other one to yfinance. A percentage of
  actors keyed by symbol keeps each symbol on one source from night to night, and a raised share keeps
  the symbols it already covered. It started at 20%, 159 of the 761 symbols, every category included
  (bond and interest_rate through ^IRX, which both list). Each sync attempt records the source that served it, and the hourly freshness check also
  alerts on a source whose attempts in the last day's scheduled runs failed more than 20%: a broken
  client serving a fifth of the assets would otherwise stay under every run's threshold.

## Evidence

`bin/rails yahoo:compare` took every configured symbol's full history from the Ruby adapter, replayed
that same answer through yfinance offline (`asset_data_replay.py`), then fetched it again through
yfinance. On 2026-11-07 all 761 symbols came out clean:

- The replayed answers gave identical rows on both sides, all 6,007,399 of them, bit for bit.
- The live pair agreed on every date, volume, dividend, split and currency. Prices differed at the fourth
  decimal on 12% of rows, across 517 dividend payers, by at most 2.5 parts per million (0.0026). That is
  Yahoo's own jitter: two yfinance runs seconds apart showed the same largest difference on A, AAL, AAP,
  AAPL and ABBV.
- Recorded answers to yfinance's own window, opening at midnight in New York, Paris and London, match the
  adapter's day-early window once trimmed.

## Consequences

- Yahoo's adjusted closes for dividend payers move by up to a few parts per million from one request to
  the next, whichever client asks, so a second fetch can't match stored bars exactly. `Assets::SyncService`
  treats closes within one unit of the fourth decimal as equal, which absorbs most of it; a re-read bar
  that moves further reads as a revision and refetches the full history, as under yfinance.
- Native code runs in the job workers. If it crashes one, Solid Queue starts a replacement and fails that
  worker's claimed jobs with `ProcessExitError`: the asset never reports, the run shows as stalled, and
  the stalled-run alert fires. The image loads the library at build time, so a library that won't load
  fails `bin/deploy` before the running app is replaced.
- We take over what yfinance's maintainers handled: Yahoo's endpoint, parameters and bot checks. A
  demanded crumb or a stale fingerprint shows as mass `FetchError`s and trips the freshness alerts.
  Re-record the fixtures after any such change.
- Python leaves the app and the image after a week of clean nightly runs with the feature at 100%
  (STO-99). Until then, setting it to 0% at `/admin/flipper` sends every symbol back to yfinance on its
  next sync, without a deploy.
- Yahoo's terms still bar commercial use. This changes how prices are fetched, not that position, which
  the day-90 data decision settles.
