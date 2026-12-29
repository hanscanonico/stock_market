# 0014 — The chart is open to everyone, and plan rules live in `Entitlement`

- Status: Accepted
- Date: 2026-11-29

## Context

Since `5128449` (2026-06-10), every visitor, guests included, could use every chart feature: full history,
comparison, display currency, and every indicator with all its periods. `Ability` granted it all, but
the gating machinery stayed in place: `gate_*` pipeline steps, free/pro branches in the asset partials, a
free period list plus a sign-up teaser and an upgrade prompt for each indicator in `config/indicators.yml`,
and a 403 in the chart-preference endpoints. None of it could trip. The live plan rules were split
between `Ability` and direct `pro?` / `free?` checks. "Screener notify is Pro-only" was stated in five
places, and each quota in two (STO-20).

## Decision

- **The chart stays open.** The owner made it permanent on 2026-11-29: history, comparison, display
  currency and every indicator are not plan features. The gates, their partial branches, their locale
  keys and the chart abilities are deleted, not kept behind a switch. Gating the chart again would be a
  new product decision, built fresh.
- **An indicator starts on `default_period`, its usual setting** (changed 2026-12-29). `pro_periods` became
  `periods`, the list everyone picks from, and `free_periods` is gone. `default_period` first held what the picker
  already added, often the shortest of the list, so our guides told their readers which period to tick and which to
  untick. It is now the setting those guides describe: 14 for the RSI, 20 for Bollinger Bands, 50 for the moving
  averages. A member's charts keep the periods they were saved with. The registry contract holds every period-taking
  indicator to a default from its own list, and `article_chart_settings_spec` holds the guides to it.
- **`Entitlement` (`app/models/entitlement.rb`) states every plan rule once**: the quotas as numbers
  (nil means unlimited, within the fair use of ADR 0035 where `MOST_*` sets a cap) and the yes/no rules (screener notify, Arena trade emails, public Arena agents). It is a plain
  module that takes a user, so models and jobs read it without building a CanCan `Ability`.
- **`Ability` turns the rules into abilities** (`create_indicator_alert`, `create_saved_screener`,
  `notify_saved_screener`, `create` and `publish Arena::Agent`) for controllers and views. Views and the pricing page read
  quota numbers from `Entitlement`. `ability_spec` is the guest/free/pro matrix.

## Consequences

- A new plan rule goes into `Entitlement`, with a row in `entitlement_spec` and, if a controller or view
  asks it, an ability and a row in the `ability_spec` matrix. A direct `user.pro?` is fine only for showing the
  plan itself (navbar badge, billing page). What a user may do, and whether to offer them Pro, comes from
  `Entitlement`: a limit is one of the free plan if its rule gives a number, and Pro lifts it.
- A rule on which the plans differ is also a line of the pricing page: it gets a place in
  `Subscriptions::PricingPage::RULES` and a `subscriptions.new.rules.<name>` text in each language.
  `pricing_page_spec` fails until it has them.
- The daily screener scan allowance has no ability: `Screeners::Allowance` reads its limit from `Entitlement`
  and counts the day's `ScreenerUsage` itself, because a scan already run that day does not count again.
- Downgraded users keep `notify: true` on their saved screens. The daily job asks
  `Entitlement.notify_saved_screener?` at send time, so they get no email.
- **A Pro trial gives Pro's rights without the Pro plan (STO-120).** `users.pro_trial_ends_at` is set once, by
  `Users::StartProTrialService`, for a free member who has never had a trial nor a Stripe subscription; the
  `:upgrade` gate notice offers it. It lasts through the seventh day after the click, in UTC, so that the date on the
  pages is a day the member still has. `users.plan` stays `free`, Stripe knows nothing of it, and `Entitlement` alone
  reads the date, so the trial ends by itself when the time passes, with no job or webhook. Any subscription
  status ends it for good, so a subscription taken during the trial and canceled later doesn't bring it back.
  At its end nothing is deleted: the member is held to the free limits exactly as after a canceled subscription.
  A visitor is offered it too, on the pricing page, and it starts as they sign in (`WantedProTrial`). The session keeps
  the wish for an hour, and an account created meanwhile keeps it itself (`users.pro_trial_wanted`): the link that
  confirms it may open in another browser, and a mail scanner that opens it must not start the seven days.
- **Alerts beyond the free limit are paused once Pro ends**, however it ends: a trial, a subscription or an admin.
  `KeepToPlanJob` does it as soon as the plan changes, and once a day for the trials, which end without any change to the
  account. `PlanMailer` tells the member which ones. The oldest stay on, and the member can choose others.
  `paused_by_plan` marks them, so that Pro turns the same ones on again and leaves off what the member paused. Switch an
  alert with its `pause` and `resume`, which keep the mark right: the database refuses one that is both on and marked.
- **So are Arena agents beyond the free limit** (`Arena::KeepToPlanService`, `arena_agents.paused_at`). Not by `active`,
  without which an agent's page is gone. The two services that trade refuse a paused agent, so it keeps what it holds,
  shares bought out for cash included, is still valued each day, finishes its round and opens no other. The oldest goes
  on, the member can choose another, and a deleted one leaves its place to the oldest that is paused. At the end of a
  trial they all trade one last morning, which is the turn of the trial's last day.
