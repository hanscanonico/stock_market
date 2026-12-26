# frozen_string_literal: true

module SubscriptionsHelper
  # A prefetched page is shown without a second request, so a click after hovering would never count as a paywall view.
  def paywall_link_to(name = nil, **options, &)
    options[:data] = { turbo_prefetch: false, **options.fetch(:data, {}) }
    return link_to(new_subscription_path, options, &) if block_given?

    link_to(name, new_subscription_path, options)
  end

  PLAN_RULE_PAGES = {
    alerts: :stock_alerts_path, screener: :screeners_path, assistants: :users_access_tokens_path,
    arena: :alpha_arena_path, backtests: :new_arena_backtest_path
  }.freeze

  # Only a member has access tokens.
  def plan_rules_link(group)
    link_to_if group != :assistants || user_signed_in?, t("subscriptions.new.groups.#{group}"),
               public_send(PLAN_RULE_PAGES.fetch(group))
  end

  def plan_value(value, fair_use: false)
    case value
    when nil then safe_join([t("subscriptions.new.no_limit"), (fair_use_mark if fair_use)].compact)
    when Integer then arena_count(value)
    when true then plan_mark("✓", t("subscriptions.new.included"), "pricing-yes")
    else plan_mark("–", t("subscriptions.new.not_included"), "text-muted")
    end
  end

  private

  def fair_use_mark
    link_to("*", "#fair_use", class: "pricing-fair-use-mark", aria: { label: t("subscriptions.new.fair_use_mark") })
  end

  def plan_mark(mark, meaning, css)
    safe_join([tag.span(mark, class: css, aria: { hidden: true }), tag.span(meaning, class: "visually-hidden")])
  end
end
