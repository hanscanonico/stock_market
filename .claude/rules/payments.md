---
paths:
  - "**/app/services/billing/**/*"
  - "**/app/controllers/stripe_webhooks_controller.rb"
  - "**/app/controllers/subscriptions_controller.rb"
  - "**/app/jobs/stripe_webhook_job.rb"
  - "**/app/jobs/use_new_card_job.rb"
  - "**/app/models/pro_price.rb"
  - "**/app/models/stripe_event.rb"
  - "**/app/models/user.rb"
  - "**/app/presenters/subscriptions/**/*"
  - "**/app/views/subscriptions/**/*"
  - "**/config/initializers/stripe.rb"
  - "**/spec/**/*stripe*"
  - "**/spec/services/billing/**/*"
  - "**/spec/requests/subscriptions_spec.rb"
  - "**/spec/system/subscription_upgrade_spec.rb"
---

# Payments (Stripe)
- **Stripe Checkout** for subscription payments (monthly)
- User model: `plan` enum (`free`/`pro`), `stripe_customer_id`, `stripe_subscription_id`, `subscription_status`, `stripe_event_at`
- Webhook endpoint: `POST /stripe/webhooks` → `StripeWebhooksController` (inherits `ActionController::Base`, skips CSRF, verifies Stripe signature)
- Webhook events handled: `checkout.session.completed`, `customer.subscription.updated`, `customer.subscription.deleted`, `invoice.payment_failed`
- Flow: webhook → `StripeWebhookJob` (lane `critical`) → `Billing::SubscriptionHandlerService`
- Deliveries are at-least-once and unordered. The `stripe_events` inbox ledger collapses redeliveries, the per-user `stripe_event_at` watermark refuses events older than the newest applied one, and subscription events resolve their user through `stripe_subscription_id` — never `stripe_customer_id`, which is deliberately retained past cancellation. Read `docs/adr/0004-stripe-webhook-ordering.md` before touching a handler in `Billing::SubscriptionHandlerService`
- Pricing page: `GET /pricing` (public; `new_subscription_path`), Billing portal: `POST /subscription/portal`
- Launch price: Pro sells at `ProPrice::CURRENT`, the regular Stripe price less the coupon `launch-price` (€4 off, forever). The coupon must exist in each Stripe mode, or checkout fails. Once it is dropped from checkout, subscribers who have it keep it
- The card is on the subscription, and the Stripe customer has none. A member who pays a refused renewal with another card gives it to the customer: `UseNewCardJob` moves it to the subscription, or Stripe would charge the refused one again the next month
- Local testing: run `stripe listen --forward-to localhost:3000/stripe/webhooks` in a separate terminal
