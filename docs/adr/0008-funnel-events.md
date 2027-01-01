# 0008 — Funnel events are sent by the server, behind consent stored on the user

- Status: Accepted
- Date: 2026-11-01

## Context

The monetization plan needs six funnel steps in PostHog: signup, email confirmation,
activation, paywall view, checkout start and subscription. Until now analytics ran only in
the browser, and only after the visitor accepted the cookie banner.

The browser cannot report all six. A subscription is applied by a Stripe webhook with no
browser attached, and a confirmation link may open on another device. Ad blockers also stop
browser events, which would hide the revenue step the plan cares about most.

Consent, however, lived only in the browser's `localStorage`, which the server cannot read.

## Decision

- **All six events go through `Funnel::TrackService`.** It refuses names outside its list, so
  a typo cannot start a new event in PostHog. `FunnelEventJob` delivers them over PostHog's
  capture API, using `Net::HTTP` rather than a gem. `subscription_started` marks the start
  only: renewals are not reported, so its `revenue` is the first payment, of a month or of a year.
- **Consent is mirrored, then stored.** `cookie_consent_controller.js` copies the browser's
  answer into a `cookie_consent` cookie, and removes it once `localStorage` no longer says yes.
  `AnalyticsConsent` stamps `users.analytics_consented_at` the first time a request from that
  user carries it. An event is sent only if the stamp is set, which is what lets a webhook
  honour the consent.
- **Events fire after commit, with a fixed timestamp and uuid.** A rollback sends nothing,
  including a Stripe event that will be retried. A retried delivery keeps its uuid, and a job
  that runs late keeps its place in the funnel. PostHog's `distinct_id` is the user's id, the
  same one the browser passes to `identify`.
- **Analytics never breaks the action it decorates.** A failure to enqueue or to claim the
  activation is reported to Sentry and the request carries on.
- **Activation fires once**, guarded by `users.activated_at` and a row lock. The migration
  backfilled that column, so existing users do not report an activation that happened long ago.
- **A paywall view is counted by the server, so links opt out of Turbo's hover prefetch.** A
  prefetched page is shown without a second request, so a click after a hover would never be
  counted, and a hover alone must not be. `paywall_link_to` sets `data-turbo-prefetch="false"`,
  and the action ignores requests marked as prefetches.

## Consequences

- Anonymous visitors are not in the funnel. It starts at signup; pageviews cover what comes
  before. That includes the pricing page, which visitors can read since December 2026: only a
  signed-in free user's visit is a paywall view.
- An event is lost if consent arrives after it. That is the point of the gate. Activation is
  still stamped, so a user who consents later never reports it.
- Consent belongs to the browser, as it always has, while the stamp belongs to the user. On a
  shared browser, one person's acceptance also stamps the next account to sign in there.
- **A refusal is mirrored too (STO-53).** The banner's Refuse button, also reached from the
  footer's "Cookie settings", sets the cookie to `refused`, and `AnalyticsConsent` then clears
  `analytics_consented_at`, so server-side events stop with the withdrawal. A missing cookie
  clears nothing: it only means this browser has not been asked.
- **The banner's answers are counted, anonymously (STO-74).** Each click posts its choice to
  `/consent_choices` with `credentials: "omit"`, and `ConsentTally` keeps one counter per day and
  choice, with no user, IP or cookie, so a refusal can be counted without tracking. Admins read the
  rate at `/admin/consent_choices`. A visitor who changes their mind counts again, and the endpoint
  is throttled per IP but otherwise trusts what it is sent, so the rate is an estimate.
- **The signup source sits outside the gate (STO-73).** `SignupAttribution` keeps the first UTM
  tags or external referrer of a session in the session cookie, and signup copies them onto
  `users.signup_*` (`direct` when there were none; null marks accounts older than the column).
  It is first-party, sent to no processor and named in the privacy policy, so it needs no consent
  and attributes every signup. Google's sign-in page is ignored as a referrer, since its redirects
  pass through the sign-in pages; the key is dropped at signup and at any sign-in.
- Delivery failures that outlast the retries stay visible in Solid Queue's failed executions.
- PostHog's revenue analytics still has to be pointed at `subscription_started`, using the
  `revenue` (minor units), `currency` and `subscription_id` properties.
- **Every signed-in person is sent as real or internal.** Events and the browser's identify `$set`
  `$internal_or_test_user`, the property behind the project's "filter out internal and test users"
  cohort. It is true for admins (STO-72) and for the accounts marked internal at `/admin/users`, false
  for everyone else. The app is the only source: a tag set by hand in PostHog is overwritten at that
  person's next visit. A change made in the admin reaches PostHog then too.
- They also `$set` a `name`, "Internal 8" or "User 9", which PostHog shows instead of an id. It holds the
  account number and never the email, so PostHog learns nothing new about anyone.
- A browser that never signed in can't be told apart, so our own signed-out visits count as real.
- **A seventh event, `backtest_completed` (STO-103)**, fires from `Arena::BacktestJob` when a backtest
  succeeds, with its strategy, horizon, length in years and full settled rounds. It measures the feature
  that is meant to become a Pro tool, not a step of the signup funnel.
- **An eighth event, `backtest_limit_reached`**, fires from `Arena::BacktestCreationService` each time the
  daily limit refuses a backtest, with the limit in force, the strategy and the horizon. Every refused try
  counts, so read it per person. Reopening an earlier run, or a run refused because another is in progress,
  sends nothing.
- **A ninth event, `pro_trial_started` (STO-120)**, fires once per account when a member starts the free Pro
  trial. It is not a subscription and never counts as `subscription_started`; its `plan` property still reads
  `free`.
- **A tenth and an eleventh, `contest_started` and `contest_joined` (ADR 0069)**, are the first of a visitor without
  an account. They are sent only if the browser accepted analytics (the consent cookie), under a random id and with
  `$process_person_profile` false, so PostHog makes no person of them. They carry the length and the number of
  players, never a name or a link.
