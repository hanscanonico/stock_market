# 0047 — A visitor leaves an address for one email at the next cross, and nothing else is kept

- Status: Accepted
- Date: 2026-12-31

## Context

Readers of `/golden-death-crosses` and of the golden cross guide ask when the cross that follows will come. The link
under each index led to the sign-up form, and few create an account for one answer. Every email of the app went to a
member: `ApplicationMailer` reads the account's language, and the links that stop an email carry a member's token
(ADR 0027). An address without an account is personal data of someone who agreed to nothing else.

## Decision

- **One table, `cross_emails`: an address, an index, the cross awaited, the last close known when it was left, the
  language of the page and when it was confirmed.** Only the S&P 500, the Nasdaq 100 and the CAC 40. The cross awaited
  is the opposite of the index's last one, among the crosses of `Articles::AverageCrossesService`, whose detection
  `/golden-death-crosses` and `/what-happened-next` share (`AverageGaps`). A cross counts only after that last close,
  so prices corrected before it can't set an email off.
- **Double opt-in.** The form sends one email, which asks to confirm. Nothing else is sent before the click. An
  address left unconfirmed is deleted after 48 hours by `Maintenance::RetentionJob`, which also deletes a confirmed
  one a year after its confirmation.
- **Opening a link never acts.** Mail filters open links, so the links to confirm, to delete the address and to
  ask again each open a page with a button, and only its `POST` acts. The deletion's `POST` checks no CSRF token, as a
  mail app's own button sends it (RFC 8058); both emails carry `List-Unsubscribe` and `List-Unsubscribe-Post`.
- **The form answers the same whether or not the address waits already.** The day's allowance is judged before the
  address. Only a new address and index get the confirmation, and one mailbox gets at most 3 in 30 days, whatever
  its spelling: the "+tag" is dropped, and the dots of a Gmail name. `cross_email_mailboxes` remembers each
  confirmation under an HMAC of the mailbox (`Mailbox.digest`), never the address, for 30 days. A bot that fills the hidden field of the
  sign-up form (`SignupBotTrap`) gets the same answer and nothing is stored. Each connection, or IPv6 /64, may post 5
  times an hour.
- **The email goes out once, then the address is deleted.** `CrossEmailsJob` runs after the indexes' syncs and again
  after the catch-up. It sends each email by itself, under the row's lock, then deletes the row in the same
  transaction, with an idempotency key that makes Resend drop a second attempt whose answer got lost. A run that
  finds the row gone sends nothing. A retry sends the same body: the renewal token is made once and kept on the row.
- **A refusal for good may be the mail account's, not the address's.** The first is reported, without the address;
  the address is deleted once refused for 3 days in a row, and takes none of the day's allowance meanwhile.
- **"Tell me about the next one too"** in that email is a new yes. Its token holds the address encrypted, since the
  row is gone, and the click saves a confirmed row for the cross that follows. No stop can reach that token, so it
  lasts 30 days. There is no newsletter: one email is
  the promise.
- **Resend's free plan sends 100 emails a day, members' included.** This feature sends at most 15 confirmations and
  30 emails at a cross a day, counted apart in `cross_email_tallies`, so confirmations never delay a cross. Past
  that, the form asks to come back the next day, and the emails at a cross wait for the next run, oldest
  confirmation first.
- **The address reaches no log, report or analytics tool.** `email` is a filtered parameter. Mailers take the row,
  whose id alone goes into jobs and Sentry, and a mail server's refusal, which can quote the address, reaches Sentry
  with its code only. The pages behind the links use the layout without analytics, and PostHog, which masks every
  field it records, never sees what is typed in the form.
- **Counted without anyone in them**: a daily total per event (asked, confirmed, deleted on request, emailed, asked
  again) in `cross_email_tallies`, and the accounts created from the email by their sign-up source, `cross_email`
  (ADR 0008). Admins read them at `/admin/cross_emails`.

## Consequences

- Members keep the indicator alert, which the page still offers them. A member's address can also be left in the
  form: it then waits like any other.
- A cross that a later correction of prices removes was still emailed: the row is gone, and nothing is sent twice.
- A day with more than 30 addresses spreads the emails over several mornings. Above that, the paid plan of Resend
  is the way to send them all on the first one.
- Changing `secret_key_base` breaks the links of the emails already sent, as with ADR 0027.
