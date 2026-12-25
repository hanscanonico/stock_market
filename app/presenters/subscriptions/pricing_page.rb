# frozen_string_literal: true

module Subscriptions
  class PricingPage
    PRO_MONTHLY_PRICE = 9

    # What Entitlement answers differently for each plan: a quota (nil without limit), or whether the plan has it.
    RULES = {
      alerts: %i[active_alert_limit],
      screener: %i[daily_screener_scan_limit saved_screener_limit notify_saved_screener?],
      arena: %i[arena_agent_limit publish_arena_agent? email_arena_trades?],
      backtests: %i[daily_backtest_limit arena_follow_limit check_arena_settings?]
    }.freeze

    Row = Data.define(:name, :free, :pro)

    def self.build = new

    def groups
      RULES.transform_values { |rules| rules.map { |rule| row(rule) } }
    end

    def pro_price = PRO_MONTHLY_PRICE

    def instrument_count = Asset.still_quoted.count

    def indicator_count = IndicatorConfig::REGISTRY.size

    private

    def row(rule)
      free, pro = %i[free pro].map { |plan| Entitlement.public_send(rule, User.new(plan: plan)) }
      Row.new(name: rule.to_s.delete_suffix("?"), free: free, pro: pro)
    end
  end
end
