# 0004 — Stripe webhook ordering and deploy gating

- Status: Accepted
- Date: 2026-07-14
- Amended: 2026-10-27 (`stripe_events` retention)

## Context

Stripe delivers webhooks at-least-once and in no guaranteed order, but the
handlers were written as if each delivery were unique and current.

`handle_payment_failed` resolved its user by `stripe_customer_id`, then wrote
`subscription_status: "past_due"` — a grace status that grants Pro. Because
`cancel_stripe_data!` deliberately retains `stripe_customer_id` (the billing
portal and the re-subscribe flow both need it), an `invoice.payment_failed` that
Stripe generated *before* a cancellation but delivered *after* it still found the
canceled account and handed its Pro entitlement back. Nothing else in the path
could stop it: there was no record of which events had been seen, and no notion
of how recent the local state already was.

Separately, `fly-deploy.yml` and `ci.yml` both triggered on push to `master` and
raced. A deploy could finish while the tests were still running, or after the
commit had already gone red.

## Decision

- **Entitlement resolves through the subscription, never the customer.** Every
  handler looks its user up by `stripe_subscription_id`, the thing the event is
  actually about. `user_for_subscription` refuses a blank id, because
  `find_by(stripe_subscription_id: nil)` would match an arbitrary canceled
  account.
- **An inbox ledger collapses redeliveries.** `StripeEvent.claim` inserts the
  event id with `ON CONFLICT DO NOTHING` (chosen over an `exists?` check so two
  racing deliveries resolve in Postgres rather than both passing the check). The
  claim runs **inside the transaction that applies the event**, so a handler that
  raises rolls the claim back with it: a failed attempt leaves no half-applied
  state, and any later attempt re-claims and re-applies cleanly.
- **A per-user watermark refuses superseded events.** `stripe_event_at` records
  the newest applied event's timestamp; a strictly older event is ignored. Only
  *strictly* older — Stripe timestamps are second-granular, so two events in the
  same second must keep their delivery order.
- **Retry is ActiveJob's job, and only for infrastructure.** Stripe never
  redelivers: `StripeWebhooksController` acks with `head :ok` as soon as the job
  is enqueued, so `StripeWebhookJob` — not the HTTP request — is the durable
  boundary. It retries `RETRYABLE_INFRASTRUCTURE_ERRORS` only. An application
  error such as `RecordInvalid` is a bug and must stay visible in failed
  executions rather than be retried into silence. ADR-0001 records why
  `ApplicationJob` alone (`ActiveRecord::Deadlocked`) was not enough.
- **Deploy is gated on CI for the same commit.** The deploy job moved into
  `ci.yml` behind `needs: [scan_ruby, scan_js, lint, test, coverage]` and an
  `if` guard for push-to-`master`. `needs` was chosen over a `workflow_run`
  trigger because it is inherently tied to the same commit SHA, avoiding
  `workflow_run`'s default-branch-checkout gotcha.

`User` is deliberately unchanged. `past_due` in `GRACE_STATUSES` is a correct
dunning window, and retaining `stripe_customer_id` past cancellation is required
by the billing portal and re-subscribe flows. Neither was the defect — resolving
entitlement *through the customer* was.

## Consequences

- A stale `invoice.payment_failed` can no longer restore Pro; the ordering and
  redelivery cases are covered by regression specs that were verified to fail
  against the original code.
- Two related behaviour changes fall out of resolving by subscription: a payment
  failure on a one-off invoice (no subscription) no longer marks the
  subscription `past_due`, and an invoice naming a subscription the user no
  longer holds is ignored.
- The ledger is an inbox, not an applied-events log. The claim precedes the type
  dispatch and the watermark check, so unhandled types and refused-as-stale
  events are ledgered too. Harmless — `StripeWebhookJob` already filters to
  `HANDLED_EVENTS`.
- `invoice_subscription_id` reads both `invoice.subscription` and
  `invoice.parent.subscription_details.subscription`: Stripe's Basil API version
  (2025-03-31) moved the pointer, and this app does not pin `api_version`, so the
  account's dashboard default decides the shape.
- `Maintenance::RetentionJob` deletes `stripe_events` rows 90 days after they
  were resolved. The ledger only has to outlive redeliveries: Stripe stops
  retrying a webhook after about 3 days and keeps events resendable for only 30.
  Rows age by `created_at` (when the claim landed), not `event_created_at`: an
  old event first delivered late, for example resent from the dashboard, keeps
  its row for the full 90 days instead of being pruned by the next sweep. A
  replay that still arrives after its row is gone is claimed afresh, and the
  watermark refuses it if it is strictly older than the user's newest applied
  event. One that is not would be applied again; that rewrites the same values
  unless a later event landed in the same second, or the event resolved no user
  the first time. Both need a replay Stripe can no longer send.
- Deploys now wait ~3–4 minutes for the test matrix instead of racing it. An
  accepted tradeoff.
