# frozen_string_literal: true

module Users
  # Once Pro ends, pauses the alerts and the Arena agents that the free plan has no room for. Once it is back, resumes
  # them.
  class KeepToPlanService
    include Callable

    def initialize(user)
      @user = user
    end

    # Returns what it has just paused.
    def call
      @user.with_lock { keep_alerts + Arena::KeepToPlanService.call(@user) }
    end

    private

    def keep_alerts
      limit = Entitlement.active_alert_limit(@user)
      limit ? pause_beyond(limit) : resume
    end

    # The oldest stay on. Read under their own locks: one that is going off just now must not be marked as paused.
    def pause_beyond(limit)
      able_to_go_off = @user.alerts_by_kind.flat_map { it.able_to_go_off.lock.to_a }
      able_to_go_off.sort_by(&:created_at).drop(limit).each { it.pause(by_plan: true) }
    end

    # A price alert waits the way it did, so a price that was passed meanwhile is told at the next check.
    def resume
      @user.indicator_alerts.paused_by_plan.find_each(&:resume)
      @user.price_alerts.paused_by_plan.includes(:asset).find_each do |alert|
        alert.resume(LiveQuotes::InstrumentPrice.build(asset: alert.asset), direction: alert.direction)
      end
      []
    end
  end
end
