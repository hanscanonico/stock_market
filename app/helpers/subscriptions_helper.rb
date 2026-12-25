# frozen_string_literal: true

module SubscriptionsHelper
  # A prefetched page is shown without a second request, so a click after hovering would never count as a paywall view.
  def paywall_link_to(name = nil, **options, &)
    options[:data] = { turbo_prefetch: false, **options.fetch(:data, {}) }
    return link_to(new_subscription_path, options, &) if block_given?

    link_to(name, new_subscription_path, options)
  end

  PLAN_RULE_PAGES = {
    alerts: :stock_alerts_path, screener: :screeners_path, arena: :alpha_arena_path, backtests: :new_arena_backtest_path
  }.freeze

  def plan_rules_link(group)
    link_to t("subscriptions.new.groups.#{group}"), public_send(PLAN_RULE_PAGES.fetch(group))
  end

  # A quota, nil for one without a limit, or whether the plan has it.
  def plan_value(value)
    case value
    when nil then t("subscriptions.new.no_limit")
    when Integer then number_with_delimiter(value)
    when true then plan_mark("✓", t("subscriptions.new.included"), "pricing-yes")
    else plan_mark("–", t("subscriptions.new.not_included"), "text-muted")
    end
  end

  private

  def plan_mark(mark, meaning, css)
    safe_join([tag.span(mark, class: css, aria: { hidden: true }), tag.span(meaning, class: "visually-hidden")])
  end
end
