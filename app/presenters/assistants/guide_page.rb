# frozen_string_literal: true

module Assistants
  class GuidePage
    LIMITS = %i[active_alert_limit daily_screener_scan_limit daily_assistant_call_limit].freeze

    def self.build = new

    def setup = @setup ||= Setup.new
    def pace = Entitlement::ASSISTANT_CALLS_PER_MINUTE

    def limits
      pricing = Subscriptions::PricingPage.build
      LIMITS.map { |rule| pricing.row(rule) }
    end
  end
end
