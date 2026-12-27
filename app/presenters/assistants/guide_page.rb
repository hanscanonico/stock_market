# frozen_string_literal: true

module Assistants
  class GuidePage
    LIMITS = %i[daily_assistant_call_limit active_alert_limit daily_screener_scan_limit saved_screener_limit
                arena_agent_limit daily_backtest_limit].freeze

    def self.build = new

    def setup = @setup ||= Setup.new
    def limits = LIMITS.map { |rule| pricing.row(rule) }
    delegate :fair_use, to: :pricing

    private

    def pricing = @pricing ||= Subscriptions::PricingPage.build
  end
end
