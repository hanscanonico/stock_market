# frozen_string_literal: true

module Users
  # Once Pro ends, pauses the alerts that the free plan has no room for. Once it is back, resumes them.
  class KeepToPlanService
    include Callable

    def initialize(user)
      @user = user
    end

    # Returns the alerts it has just paused.
    def call
      @user.with_lock do
        limit = Entitlement.active_alert_limit(@user)
        limit ? pause_beyond(limit) : resume
      end
    end

    private

    # The oldest stay on.
    def pause_beyond(limit)
      able_to_go_off = @user.alerts_by_kind.flat_map { it.able_to_go_off.to_a }
      able_to_go_off.sort_by(&:created_at).drop(limit).each { it.pause(by_plan: true) }
    end

    def resume
      @user.indicator_alerts.paused_by_plan.find_each(&:resume)
      @user.price_alerts.paused_by_plan.includes(:asset).find_each do |alert|
        alert.resume(LiveQuotes::InstrumentPrice.build(asset: alert.asset))
      end
      []
    end
  end
end
