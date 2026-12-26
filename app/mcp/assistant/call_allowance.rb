# frozen_string_literal: true

module Assistant
  # The pace that both plans share, then the calls a day of the free plan.
  class CallAllowance
    def initialize(user, pricing_url:)
      @user = user
      @pricing_url = pricing_url
    end

    def spend
      slow_down if calls_this_minute > Entitlement::ASSISTANT_CALLS_PER_MINUTE
      refuse_for_today unless AssistantUsage.spend(@user)
    end

    private

    def calls_this_minute
      Rails.cache.increment("assistant_calls/#{@user.id}/#{Time.current.to_i / 60}", 1, expires_in: 2.minutes).to_i
    end

    def slow_down
      raise Refusal,
            I18n.t("assistant.too_fast", limit: Entitlement::ASSISTANT_CALLS_PER_MINUTE, count: 60 - Time.current.sec)
    end

    def refuse_for_today
      raise Refusal,
            I18n.t("assistant.limits.calls", limit: Entitlement.daily_assistant_call_limit(@user), url: @pricing_url)
    end
  end
end
