# 0049 — A letter to oneself leaves once, at the first close past its fall, then is deleted

- Status: Accepted
- Date: 2026-12-31

## Context

Investors are told to write down, while markets are calm, why they own what they own and what they will do in a fall.
Nobody sends that note back when the fall comes. `/letter-to-yourself` keeps it and sends it the day the S&P 500 closes
10% or 20% below its high. A letter is private writing from someone without an account, and the site had no encrypted
column and no email that went to an address without an account (ADR 0047 adds one at the same time, apart).

## Decision

- **One table, `letters`: the text, the address, the fall (10 or 20), the language of the page, the day it was
  written, when it was confirmed and the last close known then (`after_date`).** Only the S&P 500.
- **The fall is that of `/stock-market-corrections` or of `/bear-markets`**: `Assets::CorrectionsService` or
  `Assets::BearMarketsService` on the stored closes, read through `Letters::Fall`. A letter is due once the last fall
  of its size first closed past the line after `after_date`. A letter written during a fall waits for the next one.
  `after_date` is the newest close that has happened in New York, stored or not, so a fall that the reader may already
  have seen doesn't set the letter off. Choosing another fall resets it.
- **Encrypted with Active Record encryption**: the text, and the address deterministically, so that it can still be
  looked up. The keys are derived from `secret_key_base` (`config/initializers/active_record_encryption.rb`), which
  every environment already has, so no environment needs a manual step. A new `secret_key_base` makes the letters
  unreadable, as it already voids the links of ADR 0027.
- **Double opt-in, and the confirmation holds no text.** The form sends one email with a link; opening it shows only
  the date and the fall, and a button that confirms. Otherwise the form would carry messages to strangers. An address
  keeps at most three letters, and one mailbox, whatever its spelling (`Mailbox.digest`), gets at most three
  confirmations of letters in 30 days, counted in `letter_mailboxes`, apart from those of ADR 0047. The day's allowance is judged
  before the address is looked at, and the form answers the same past either limit, and to a bot that fills the hidden
  field of `SignupBotTrap`. Each network (an IPv4 address, an IPv6 /64) may post five times an hour. An unconfirmed
  letter is deleted after two days by `Maintenance::RetentionJob`.
- **The link is the account.** Its token, signed with a random secret of the row, opens a page to read, change or
  delete the letter, for 13 months: each yearly reminder brings a new one, and an id given again by a restored backup
  opens nothing. An expired link and a made-up one get the same page, which says a reminder brings a new one. It travels as a query parameter, which the logs and Sentry filter, never in the path, and the page uses
  the layout without analytics. PostHog's autocapture never takes what a field holds, and its recordings hide all text.
  The page's forms carry the CSRF token, and the layout's `strict-origin` referrer policy gives their posts the Origin
  that the check needs (`no-referrer` would send a null one).
- **It leaves once.** `LettersJob` runs after the catch-up of the syncs and queues one `LetterDeliveryJob` per letter.
  The job sends under the row's lock and deletes the row in the same transaction, with an idempotency key so that
  Resend drops a second attempt whose answer got lost. A retried job, a second run, a new import or a corrected price
  finds the row gone. Resend keeps a key 24 hours, so the time of the first attempt is saved before the email goes. An
  answer or a failure that says nothing left (a 4xx, a connection, DNS or TLS handshake that failed) clears it,
  unless an earlier attempt set it: that one may have gone. Confirming the letter clears it too,
  as does giving it another fall, which also ends a hold: the email that comes next is another one.
- **A letter whose email may have gone is held, never sent twice and never deleted at once.** An arrival attempted more
  than 20 hours earlier, with no outcome, gets `held_at` and is reported to Sentry by id. It leaves the runs and waits
  30 days: after a look at Resend's logs, the owner clears `held_at` and `attempted_at` in the console to send it the
  next morning, or deletes it. `Maintenance::RetentionJob` deletes it after that. A reminder or a confirmation in that
  state counts as sent.
- **Within 25 emails a day**, counted in `letter_tallies`: 8 confirmations, and 17 letters and reminders, apart, so
  that forms posted all morning never hold a letter back. Resend's free plan sends 100 a day for the whole site: ADR
  0047 takes 45 (15 confirmations and 30 emails at a cross), letters 25, and 30 stay for members' emails. Letters due
  the same day leave oldest confirmation first, over as many days as needed; past the confirmations of the day the form
  asks to come back the next day.
- **Once a year a reminder**, with the link, and no text. No answer keeps the letter: someone who stopped reading our
  emails is who it is for.
- **Deleting a confirmed account deletes the letters sent to its address.** Nothing else ties a letter to an account.
- **The email at the fall** gives the letter, then the first close past the line, the latest close against the high,
  how many falls of that size came before since 1950 and how long half of them took to be back at their high. No
  advice, and no figure on what panic costs.

## Consequences

- A bounce after the mail server accepted an email reaches us only through Resend's webhooks, which the site doesn't
  receive yet. A refusal for good, as in ADR 0047, is counted and reported once with its code only, and the letter is
  deleted once refused for three days: one refusal may be the mail account's rather than the address's. An arrival
  that may have gone before it was refused is held instead.
- An attempt whose outcome is still unknown after 20 hours (a mail server that stopped answering mid-send for longer
  than the retries) waits for the owner rather than going twice. The emails at a cross (ADR 0047) delete nothing unsent:
  their row stays until an email goes. A reminder in that state holds back a fall that comes before the next day's run.
- The email at the fall holds the letter: it stays in Resend's logs for as long as Resend keeps them. The page and the
  privacy policy say so.
- With 17 a day, 170 letters at one fall take ten mornings. Above that, Resend's paid plan, or one shared count of the
  emails of the whole site.
- Admins see no letter and no address; the tallies are read with `bin/prod_sql`.
