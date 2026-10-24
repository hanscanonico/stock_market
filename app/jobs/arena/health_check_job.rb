# frozen_string_literal: true

module Arena
  # Alerts on rounds still open past ends_on (June 2026: 9 rounds stuck two weeks, silently). Deactivated
  # agents never settle their last round, and continuous rounds (ends_on nil) never settle at all.
  class HealthCheckJob < ApplicationJob
    queue_as :maintenance

    def perform
      today = Assets::Value.maximum(:date)
      return if today.nil?

      stuck = Arena::Round.status_open
                          .joins(:agent).merge(Arena::Agent.active)
                          .where(ends_on: ...today).count
      return unless stuck.positive?

      Rails.logger.error("Arena::HealthCheckJob: #{stuck} rounds still open past ends_on")
      return unless Sentry.initialized?

      Sentry.capture_message("Arena: #{stuck} rounds still open past ends_on", level: :error)
    end
  end
end
