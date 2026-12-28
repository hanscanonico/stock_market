# frozen_string_literal: true

module Arena
  # Runs a user's test again with its numbers moved, about a minute at a time: a check of every stock takes ten
  # minutes, and the tests that others start meanwhile go first.
  class SettingsCheckJob < ApplicationJob
    SLICE = 1.minute
    SHOW_EVERY = 5.seconds

    queue_as :backtests
    queue_with_priority 5
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    def perform(check)
      return unless check.status_running?

      run_versions(check)
      check.missing.empty? ? check.update!(status: "succeeded") : self.class.perform_later(check)
    rescue StandardError => e
      check.update!(status: "failed")
      Rails.logger.error("Arena::SettingsCheckJob check=#{check.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { settings_check_id: check.id }) if Sentry.initialized?
    ensure
      check.backtest.broadcast_refresh
    end

    private

    def run_versions(check)
      stops_at = SLICE.from_now
      shown_at = Time.current
      check.missing.each do |setting, step|
        run = replay(check.backtest, setting, step)
        check.add(setting, step, run.equity.last.last, ready_on: run.ready_on)
        break if Time.current >= stops_at
        next if shown_at > SHOW_EVERY.ago

        check.backtest.broadcast_refresh
        shown_at = Time.current
      end
    end

    def replay(backtest, setting, step)
      agent = backtest.agent
      agent.config = setting.move_in(backtest.config, step) if setting
      ReplayService.call(agent: agent, starts_on: backtest.starts_on, ends_on: backtest.data_through,
                         late_starts: false)
    end
  end
end
