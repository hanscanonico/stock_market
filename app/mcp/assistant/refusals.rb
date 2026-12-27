# frozen_string_literal: true

module Assistant
  # Why a record wasn't created. A limit of the free plan is named, with its number, the page that frees a place and
  # the pricing page. A cap that Pro has too is fair use, told without a word about Pro.
  module Refusals
    Limit = Data.define(:key, :page, :rule)

    FREE_LIMITS = {
      alert_quota_exceeded: Limit.new("alerts", :indicator_alerts_path, :active_alert_limit),
      saved_screener_quota_exceeded: Limit.new("saved_screeners", :saved_screeners_path, :saved_screener_limit),
      agent_limit_reached: Limit.new("arena_agents", :arena_agents_path, :arena_agent_limit),
      public_needs_pro: Limit.new("public_agents", :arena_agents_path, :arena_agent_limit),
      daily_limit: Limit.new("backtests", :arena_backtests_path, :daily_backtest_limit)
    }.freeze

    private

    def refuse(record, because:)
      raise Refusal, over_free_limit(record) ||
                     I18n.t("assistant.#{because}", reason: record.errors.full_messages.to_sentence)
    end

    def over_free_limit(record)
      reached = record.errors.details[:base].find { |detail| FREE_LIMITS.key?(detail[:error]) }
      return unless reached

      limit = FREE_LIMITS.fetch(reached[:error])
      return unless Entitlement.public_send(limit.rule, user)

      I18n.t("assistant.limits.#{limit.key}", count: reached[:count], page: address_of(limit.page), url: pricing_url)
    end
  end
end
