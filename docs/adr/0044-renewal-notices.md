# 0044 — A member is told by email before their yearly plan renews

- Status: Accepted
- Date: 2026-12-28

## Context

Pro is sold by the year since 2026-12-28, and renews by itself. Article L215-1 of the French consumer code then wants
the member told in writing that they can refuse the renewal: a letter or an email about that alone, between three
months and one month before the last moment to refuse, which it gives in a visible box. Without it, the member can end
the plan at any time after the renewal and get back what is left of the year.

Stripe's own reminders can't be relied on for this: their text isn't ours, so nothing says that they carry the box.

## Decision

- **Every member with a yearly plan is told**, wherever they live: we don't know their country.
- **`RenewalNoticesJob` asks Stripe each day** which yearly plans renew within two months. We keep no copy of the
  renewal dates, which could go stale: Stripe is the one that charges. A plan already canceled is left out.
- **The price is that of the next invoice**, which Stripe previews: a coupon on the plan counts.
- **`users.renewal_notice_sent_at` is written once the email has left**, not when it is queued. Until then the job
  queues it again each day, and the mailer sends nothing to a member already told. A crash between the two can
  send it twice, which is better than never. The column is also our record of when each member was told.
- **The first try is two months ahead**, which leaves a month of tries. From six weeks ahead, a plan whose
  member hasn't been told raises an alert each day, and so does one that no account holds.
- **After the legal limit the email still goes out**: late is better than a charge without a word.
- **The last moment to cancel is the renewal itself**, given with its time: a plan canceled in Stripe's portal before it
  isn't charged. French emails give it in Paris time, the others in UTC.
- **Monthly plans get none**: a month is over before a notice a month ahead could be sent.

## Consequences

- A price sold by the year is covered whatever its amount or lookup key: the job goes by the price's interval.
- The email is no recurring email (ADR 0027): it has no link to stop it.
