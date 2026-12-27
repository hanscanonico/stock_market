# frozen_string_literal: true

module Subscriptions
  class PricingPage
    # What the Stripe price behind price_id_monthly charges.
    PRO_MONTHLY_PRICE = 9
    CURRENCY = "EUR"

    # What Entitlement answers differently for each plan: a quota (nil without limit), or whether the plan has it.
    RULES = {
      alerts: %i[active_alert_limit],
      screener: %i[daily_screener_scan_limit saved_screener_limit notify_saved_screener?],
      assistants: %i[daily_assistant_call_limit],
      arena: %i[arena_agent_limit publish_arena_agent? email_arena_trades?],
      backtests: %i[daily_backtest_limit arena_follow_limit check_arena_settings?]
    }.freeze

    # Without a limit on Pro, but with a pace or a cap that both plans share (ADR 0035).
    FAIR_USE = %i[saved_screener_limit daily_assistant_call_limit arena_agent_limit daily_backtest_limit].freeze

    Row = Data.define(:name, :free, :pro, :fair_use)

    def self.build = new

    def groups
      RULES.transform_values { |rules| rules.map { |rule| row(rule) } }
    end

    def row(rule)
      free, pro = %i[free pro].map { |plan| Entitlement.public_send(rule, User.new(plan: plan)) }
      Row.new(name: rule.to_s.delete_suffix("?"), free: free, pro: pro, fair_use: FAIR_USE.include?(rule))
    end

    def pro_price = PRO_MONTHLY_PRICE

    def currency = CURRENCY

    def instrument_count = Asset.still_quoted.count

    def fair_use
      { calls: Entitlement::ASSISTANT_CALLS_PER_MINUTE, agents: Entitlement::MOST_ARENA_AGENTS,
        screens: Entitlement::MOST_SAVED_SCREENERS }
    end

    def indicator_count = IndicatorConfig::REGISTRY.size
  end
end
