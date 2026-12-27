# 0031 — Big moves on a watchlist are emailed once a day

- Status: Accepted
- Date: 2026-12-24

## Context

A price alert (ADR 0030) needs a number for each asset. Somebody who watches twenty stocks wants to know which one
moves today, without choosing twenty prices. The daily change is known during the session since ADR 0026.

## Decision

- **One setting for the whole watchlist**: no email, or moves of 3, 5 or 10% since the last close. It is off until the
  user chooses, and free on every plan, since it brings people back to a list they already keep.
- **`CheckWatchlistMovesJob` runs every five minutes, two minutes after the price alerts.** Both read prices through
  `LiveQuotes::NewestPricesService`, at most five requests a run, so neither takes more than 5 of the lists' 20
  requests a minute. An asset that several people watch is asked for once.
- **At most one email for each asset and day of its exchange** (`watchlist_items.moved_on`), whichever way it moves next
  and whatever size the user chooses meanwhile. The moves found by one run go out together.
- **Only a price made while the market is open counts**, not one from before the opening or after the close, nor a
  daily close. Otherwise an asset that the nightly import missed would announce yesterday's move in the morning.
- **Interest rates are left out.** Their change is written in points, and a percentage of a yield says little.

## Consequences

- A move made only in the last minutes of a session can be missed.
- A gap at the weekend is told once: on Sunday evening for a future, whose trades already count in Monday, and on Monday
  for a currency, as the source still counts Friday's move in on Sunday evenings.
- Past 100 watched assets, each one is looked at less often than every five minutes.
- The email is queued before the item is marked: a run that dies in between sends it twice rather than never.
