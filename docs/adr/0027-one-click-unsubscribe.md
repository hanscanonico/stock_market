# 0027 — Recurring emails stop without signing in

- Status: Accepted
- Date: 2026-12-24

## Context

Five kinds of email go out again and again: indicator alerts, saved screens, followed strategies, agents' trades
and Claude's trades. Each linked to a page that asks to sign in before it stops anything. Gmail and Yahoo expect
bulk mail to carry a one-click unsubscribe (RFC 8058), and a reader who can't find one reports the mail as spam.

## Decision

- **`ApplicationMailer#recurring_mail` sends every one of them.** It adds the link at the end of the email and the
  `List-Unsubscribe` and `List-Unsubscribe-Post` headers. An email sent once, such as a password link, uses `mail`.
- **The token is a Rails signed id with a purpose for each kind** (`RecurringEmail`). It stops that kind of email for
  that user and opens nothing else. It never expires, since an old email must still work.
- **Opening the link only asks.** Mail filters open links, so only a `POST` stops the emails. The `POST` checks no
  CSRF token: a mail service sends it, with no session. The page works in any browser.
- **The address stays between the reader and the app.** The page has its own layout, without the analytics scripts, and
  sends no referrer to the next page.
- **Stopping keeps what the user made.** Alerts are paused, saved screens and agents lose only their emails. A followed
  strategy is nothing but its emails, so it is removed, as its own button does.

## Consequences

- A new recurring email needs a kind in `RecurringEmail::KINDS`, a branch in `RecurringEmails::StopService`, a page to
  go back to in `UnsubscriptionsHelper` and its texts in `config/locales/recurring_emails.*.yml`.
- Changing `secret_key_base` breaks the links of the emails already sent.
