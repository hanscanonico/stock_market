# 0039 — New members get four emails in their first two weeks, each once at most

- Status: Accepted
- Date: 2026-12-27

## Context

A new member who signs up and leaves never sees alerts, the watchlist, the screener or what Pro adds. Four short
emails over the first two weeks each point at one of them. They must never repeat, pile up after a missed run, or reach
the members who joined before them.

## Decision

- **Days count from the first confirmation**, kept in `users.welcome_emails_from`. `confirmed_at` can't serve: Devise
  sets it again when a changed address is confirmed. A Google sign-up is confirmed as it is created, so it starts
  then. The column was added empty, so the members already confirmed get none.
- **Steps on days 1, 4, 8 and 13** (`WelcomeEmail::STEPS`): a first alert, the watchlist, a saved screen, Pro.
- **A step goes out on its day or the next, never later.** `WelcomeEmailsJob` runs once a day, in the morning in New
  York and the afternoon in Paris. If it misses both days, the step is lost. Steps are at least two days apart, so two
  windows never share a day and a member gets one email a day at most, however many runs there are.
- **A step whose action is done is skipped for good**: an alert, a watched asset, a saved screen, or Pro, also while the
  free trial of it runs. The last email offers that trial to those who can still take it.
- **`users.welcome_emails_step` is the first step not yet claimed.** A run claims the step due under the row's
  lock before queuing its email, so two runs can't both send it. A run that dies in between loses that email rather
  than sending it twice.
- **The emails are recurring emails (ADR 0027), of kind `welcome`.** Their link empties `welcome_emails_from`, which
  ends the series. The account page lists no email settings, and the series lasts two weeks, so it isn't there either.
- **Every link of our emails that leads to a page open to visitors carries `member=true`.** `ApplicationController` then
  asks a reader who is signed out to sign in, and brings them back: without it the page offers them to sign up.

## Consequences

- Adding a step means a day at least two after the one before it, a mailer method, its texts and its `done_by?` rule.
