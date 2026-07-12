# frozen_string_literal: true

module Arena
  # Monitoring for the daily pipeline, kept out of the orchestration job
  # (Arena::DailyJob) so that job stays focused on advancing agents. Runs shortly
  # after it and alerts if any active agent's round is still open past its ends_on
  # — the signature of the June 2026 incident, where 9 rounds sat open for two
  # weeks with no alert after a root error was swallowed.
  #
  # Only active agents are checked: a deactivated agent never settles its final
  # round, and that's expected, not an alert. Continuous rounds have ends_on: nil
  # and are excluded by the range predicate (they never settle).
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
