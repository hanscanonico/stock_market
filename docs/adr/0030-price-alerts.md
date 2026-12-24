# 0030 — Price alerts are checked every five minutes and go off once

- Status: Accepted
- Date: 2026-12-24

## Context

An alert could only watch an indicator, on daily closes. "Tell me when Apple passes $350" had no answer, although
ADR 0026 brought current prices. That record fetches a price only for a page somebody looks at, and nobody looks
while an alert waits.

## Decision

- **A job asks for prices nobody is looking at**, an exception to ADR 0026 that ADR 0031 shares. `CheckPriceAlertsJob` runs every
  five minutes on the `quotes` lane and asks only for the assets with an active price alert, once each, 20 a request.
  It obeys the same limits and pauses as the pages, and takes at most 5 of the lists' 20 requests a minute: past 100
  assets, those longest without a price go first.
- **A price above the current one waits for a rise, one below it for a fall.** The user types one number,
  beside the current price of the asset they chose.
- **It goes off once.** The row is claimed under a lock, so two overlapping checks can't both take it. The email is
  queued next, and the row marked after that (`notified_at`): a run that dies in between is made up for by the next
  one, at worst with a second email. Going on waiting means setting a new alert.
- **An email the mail server can't take for a moment is sent again**, for over an hour (`EmailDeliveryJob`, for every
  email sent from a job). Each email has one key for all its attempts, which Resend uses to send it once. A refusal for
  good stays a failed job.
- **The email gives the price's own time.** The source sends some prices 10 to 15 minutes late, such as the VIX and
  US rates. A price made before the alert was set doesn't count.
- **A price touched between two checks counts**, by the day's high or low that comes with each current price. The email
  gives that high or low, and the price it was back at. A session that opens after the alert was set counts whole. In the
  one under way, a high from before the alert says nothing, so its range only counts once a check has seen it short of
  the alert's price (`range_short_on`), at a price made since the alert.
- **Only for shares, ETFs, indexes and coins**, whose range covers the session. The source starts the range of a currency
  over at 22:00 UTC, and that of a future the evening before. In the first 10 minutes of a session it could still be the
  last one's, so it waits; a high doesn't go away.
- **The daily close stands in** while the source gives no current price, if it is newer than the price the alert was
  set beside. The close of the same session counts only for an alert set during it.
- **A split moves the price to the new scale**, once for each split after the day the price was typed. On the day of
  the split, before our closes know of it, nothing goes off.
- **No alert on a symbol that is no longer quoted**, as after a takeover. It would wait forever, so `Retirable` keeps it
  out of the lists and the forms refuse it. An alert set before says so, and no longer counts towards the limit. An
  outage retires nothing: the symbol must have left `config/symbols/` too, or its takeover be recorded there (ADR
  0016). A symbol imported by hand, outside those files, counts as retired 10 days after its last import.
- **Both kinds of alert share one limit** on the free plan, one unsubscribe link and one page.

## Consequences

- A currency's, a commodity's or a rate's price touched only between two checks is missed. The pages say so.
- A price touched and left before the first check that has a price made since the alert, and the day's high and low, is
  missed, and those say nothing more that day. The current price still does.
- A wrong high or low in the source's data sets an alert off.
- Indicator alerts are checked on daily closes, and during the session on request (ADR 0032). The alerts page gives
  the value that a close at the current price would give, for indicators that can read a day in progress (ADR 0032).
- With the `live_quotes` switch off, price alerts follow daily closes, whatever the texts say.
- A split that the source leaves out of its bars sets the alert off wrongly.
