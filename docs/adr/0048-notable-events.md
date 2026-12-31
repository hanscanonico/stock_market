# 0048 — The admins get one email a day when the markets give a page something to say

- Status: Accepted
- Date: 2026-12-31

## Context

The days people look for a statistic are the days it happens: a death cross, a fall of 10%, a first record in
months. The pages that answer them existed, and nobody watched the markets for those days. Automated posting is out:
X asked for a human check after automated replies (December 28, 2026).

## Decision

- **A list of events, each read from the page that covers it.** `NotableEvents::FindService` builds the page
  presenters and keeps what happened on or after a day: crosses (`AverageCrosses::IndexPage`, through
  `AverageGaps`), the first close 10% and 20% under a high, the first record close after three months without one,
  the best and the worst day of the last 12 months, the 7th close in a row up or down, a Claude model first or last of
  an Arena round of a month or more, and the last session of a month, a quarter or a year. Each index is one that its
  page covers. Nothing is computed again: two services gained a field (`record_dates`, a bear market's `high_on`).
- **One row per event, `notable_events`**, keyed by kind, index or round, direction and date. An event within 10
  days of one already kept, of the same kind, index and direction, is the same one moved by a corrected price. A
  best or worst day is matched on its own date only, since a crash brings several in a week.
  The row is what makes an event go out once; the public line planned for the home page can read the same table.
- **Its own date.** Each run looks 10 days back, so an event found after a failed import says the day it happened.
  While the table is empty, as on the first deploy, a run looks 2 days back only, so a late deploy sends no history.
  Then it never looks before the date of the earliest event kept (its own date, not the day it was found), so the
  days before the first email stay history while an event of that same day found later still goes out.
- **A period's end once its figures are final.** Each headline figure must reach the period's last session, or its
  last day for bitcoin, whose bar comes the next morning; a figure whose asset has a bar after the period counts as
  it is, so a market closed on the last day never holds the email back.
- **One email a day at most**, to each admin, the rarest kind first. The emails are queued under the rows' lock, then
  the rows are marked: a failure leaves them for the next run, and a second copy is dropped by the mail server
  through the key `notable-events-<day>-<user>`, which `EmailDeliveryJob` now keeps when the sender gives one. An
  event found after the day's email waits for the next day.
- **When.** `NotableEventsJob` runs on `notifications` at 05:50 UTC, once the funds and gold of the markets pages are
  in, and at 11:20 UTC, once the Arena's rounds have settled.
- **What the email holds**: the fact with its date, the page's own sentence on what followed next to ordinary days
  (the pages of best and worst days and of streaks have none, so those go without),
  the English page's address and share picture, a draft post in English, and a search of X for that day. The admin
  posts by hand, or not.

## Consequences

- The facts are those of closing prices, the next morning in Paris; nothing within the day.
- An event found more than 10 days late is not sent, and a streak is only seen while it runs.
- The best day of the last 12 months can be one that only became the best because a bigger one left the window, if
  that window moved during the 10 days looked back.
