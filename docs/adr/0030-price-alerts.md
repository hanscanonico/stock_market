# 0030 — Price alerts are checked every five minutes and go off once

- Status: Accepted
- Date: 2026-12-24

## Context

An alert could only watch an indicator, on daily closes. "Tell me when Apple passes $350" had no answer, although
ADR 0026 brought current prices. That record fetches a price only for a page somebody looks at, and nobody looks
while an alert waits.

## Decision

- **A job asks for prices nobody is looking at**, the one exception to ADR 0026. `CheckPriceAlertsJob` runs every
  five minutes on the `quotes` lane and asks only for the assets with an active price alert, once each, 20 a request.
  It obeys the same limits and pauses as the pages.
- **A price above the current one waits for a rise, one below it for a fall.** The user types one number. The price
  the direction came from is the one shown on the form.
- **It goes off once.** The row is claimed under a lock before the email is queued, so two overlapping checks can't
  send it twice. Going on waiting means setting a new alert.
- **The email gives the price's own time.** The source sends some prices 10 to 15 minutes late, such as the VIX and
  US rates. A price made before the alert was set doesn't count.
- **The daily close stands in** while the source gives no current price, from the first close after the alert was set.
- **A split moves the price to the new scale**, once for each split after the day the price was typed. On the day of
  the split, before our closes know of it, nothing goes off.
- **Both kinds of alert share one limit** on the free plan, one unsubscribe link and one page.

## Consequences

- A price touched only between two checks is missed. The pages and the form say so.
- Indicator alerts stay on daily closes: their values are defined on them (ADR 0006).
- 100 assets with an alert cost five requests every five minutes, out of the 30 a minute of ADR 0026.
