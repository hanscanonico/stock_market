# 0036 — New members get four emails in their first two weeks, each once at most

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
- **A step goes out on its day or the next, never later.** `WelcomeEmailsJob` runs once a day, at a time that is the
  morning in New York and the afternoon in Paris; a run that missed both days drops the step for good. Steps are at least two days apart, so two windows never share a day and a member
  gets one email a day at most, however many runs there are.
- **A step whose action is done is skipped for good**: an alert, a watched asset, a saved screen, or Pro, also while the
  free trial of it runs. The last email offers that trial to those who can still take it.
- **`users.welcome_emails_step` counts the steps sent or skipped.** A run moves it on with a compare-and-set update
  before queuing the email, so two runs can't both send a step. A run that dies in between loses that email rather
  than sending it twice.
- **The emails are recurring emails (ADR 0027), of kind `welcome`.** Their link empties `welcome_emails_from`, which
  ends the series. The account page lists no email settings, and the series lasts two weeks, so it isn't there either.

## Consequences

- If the job fails two days in a row, the step due then is lost.
- Adding a step means a day at least two after the one before it, a mailer method, its texts and its `done_by?` rule.
