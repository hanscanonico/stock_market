# frozen_string_literal: true

module Assistant
  # Why a record wasn't created. A limit of the free plan is named, with its number, the page that frees a place and
  # the pricing page. A cap that Pro has too is fair use, told without a word about Pro.
  module Refusals
    Limit = Data.define(:key, :page)

    FREE_LIMITS = {
      alert_quota_exceeded: Limit.new(key: "alerts", page: :indicator_alerts_path),
      saved_screener_quota_exceeded: Limit.new(key: "saved_screeners", page: :saved_screeners_path),
      agent_limit_reached: Limit.new(key: "arena_agents", page: :arena_agents_path),
      public_needs_pro: Limit.new(key: "public_agents", page: :arena_agents_path),
      daily_limit: Limit.new(key: "backtests", page: :arena_backtests_path)
    }.freeze

    private

    def refuse(record, because:)
      raise Refusal, over_free_limit(record) ||
                     I18n.t("assistant.#{because}", reason: record.errors.full_messages.to_sentence)
    end

    def over_free_limit(record)
      return unless Entitlement.free_limits?(user)

      reached = record.errors.details[:base].find { |detail| FREE_LIMITS.key?(detail[:error]) }
      return unless reached

      limit = FREE_LIMITS.fetch(reached[:error])
      I18n.t("assistant.limits.#{limit.key}", count: reached[:count], page: address_of(limit.page), url: pricing_url)
    end
  end
end
