# 0033 — Alerts also reach phones and computers as notifications

- Status: Accepted
- Date: 2026-12-24

## Context

Price alerts are checked every five minutes (ADR 0030) and indicator alerts can be too (ADR 0032), but the news left by
email alone, which few people read within minutes. The site can already be installed on a home screen, and every browser
can show a site's notifications while none of its pages is open.

## Decision

- **Web Push, with the `web-push` gem.** No app to install and no provider to sign up with: the server sends each
  message, encrypted, to the push service of the browser's maker, which passes it on and can't read it.
- **Beside the email, never instead of it.** A notification can be dropped by the service or the device without a word.
- **Turned on for each device, from the page of the alerts.** The browser gives an address and two keys, kept in
  `push_subscriptions`. A first notification leaves at once, so the user sees that they arrive.
- **For news that an hour's wait would spoil**: price and indicator alerts, big moves on the watchlist and followed
  strategies about to trade (ADR 0032). The daily emails, saved screens and the Arena's trades of the day before, have
  none.
- **A `PushNewsJob` writes one message a user**, with the title of the email, and `PushNotificationJob` sends it to one
  device each, so trying one again doesn't notify the others twice. A push service holds it for 12 hours at most: a
  phone switched off for longer has the email. News of a trade to come is dropped at the close.
- **A trade to come is notified once** (`arena_follows.notified_on`), apart from the mark of its email
  (`announced_on`): the second run before a close queues again an email that hasn't left yet.
- **The signing keys come from the app's secret** (`PushKeys`), so there is no other one to keep. Changing that secret
  ends every subscription, so each keeps the public key it was made with (`server_key`): the others are left alone, and
  the page offers to turn notifications on again.
- **Only the push services of the known browsers are accepted** (`PushSubscription::ADDRESS`), since the server sends
  requests to an address that a browser gave. Its path is the device's own: Sentry never gets it.

## Consequences

- A device that the push service no longer knows is forgotten at the next notification. Its page then offers to turn
  them on again. Any other refusal stays a failed job, since the fault would be ours. A user has 10 devices at most, the
  newest.
- On an iPhone or iPad, only a site added to the home screen can show notifications. The page says so.
- Signing out doesn't stop them, as sessions also end on their own. Turning them off does, or another account turning
  them on in the same browser.
- Stopping the emails about the watchlist or a strategy stops their notifications too.
