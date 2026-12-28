# frozen_string_literal: true

module Subscriptions
  class PricingPage
    # What Entitlement answers differently for each plan: a quota (nil without limit), or whether the plan has it.
    RULES = {
      backtests: %i[daily_backtest_limit arena_follow_limit check_arena_settings?],
      screener: %i[daily_screener_scan_limit saved_screener_limit notify_saved_screener?],
      alerts: %i[active_alert_limit],
      arena: %i[arena_agent_limit publish_arena_agent? email_arena_trades?],
      assistants: %i[daily_assistant_call_limit]
    }.freeze

    # Without a limit on Pro, but with a pace or a cap that both plans share (ADR 0035).
    FAIR_USE = %i[saved_screener_limit daily_assistant_call_limit arena_agent_limit daily_backtest_limit].freeze

    DOLLARS_PER_EURO = "EURUSD=X"

    Row = Data.define(:name, :free, :pro, :fair_use)

    # How the visitor would pay: a key of ProPrice::BILLINGS.
    attr_reader :billing

    def self.build(...) = new(...)

    def initialize(billing: "monthly")
      @billing = billing
    end

    def groups
      RULES.transform_values { |rules| rules.map { |rule| row(rule) } }
    end

    def row(rule)
      free, pro = %i[free pro].map { |plan| Entitlement.public_send(rule, User.new(plan: plan)) }
      Row.new(name: rule.to_s.delete_suffix("?"), free: free, pro: pro, fair_use: FAIR_USE.include?(rule))
    end

    # The two emails to show, each nil when the last close gives it nothing to say.
    def alert_email = @alert_email ||= IndicatorAlerts::SampleEmail.build
    def screen_email = @screen_email ||= SavedScreeners::SampleEmail.build

    def guarantee_days = ProPrice::GUARANTEE.in_days.to_i

    # What each billing comes to for those who read the prices of the site in dollars.
    def dollars
      euro = Asset.find_by(symbol: DOLLARS_PER_EURO) if I18n.locale == :en
      euro&.recently_priced? ? ProPrice::BILLINGS.transform_values { it * euro.current_price } : {}
    end

    def instrument_count = Asset.still_quoted.count

    def fair_use
      { calls: Entitlement::ASSISTANT_CALLS_PER_MINUTE, agents: Entitlement::MOST_ARENA_AGENTS,
        screens: Entitlement::MOST_SAVED_SCREENERS }
    end

    def indicator_count = IndicatorConfig::REGISTRY.size
  end
end
