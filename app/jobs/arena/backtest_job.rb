# frozen_string_literal: true

module Arena
  # Its own worker and one run at a time: a replay holds a thread for up to ~20 minutes and about half a gigabyte
  # (docs/adr/0013-arena-backtest-engine.md).
  class BacktestJob < ApplicationJob
    queue_as :backtests
    limits_concurrency key: "arena_backtests", duration: 2.hours # must outlast the slowest replay (~20 min)

    def perform(backtest)
      return if backtest.finished?

      backtest.update!(status: "running", started_at: Time.current)
      run = ReplayService.call(agent: backtest.agent, starts_on: backtest.starts_on, ends_on: backtest.data_through)
      BacktestRecordingService.call(backtest: backtest, run: run)
      track_completion(backtest)
    rescue StandardError => e
      fail_run(backtest, e)
    ensure
      backtest.broadcast_refresh
    end

    private

    def track_completion(backtest)
      Funnel::TrackService.call(
        user: backtest.user, event: :backtest_completed,
        properties: { strategy_key: backtest.strategy_key, horizon: backtest.horizon,
                      years: backtest.years,
                      rounds: backtest.rounds_count }
      )
    end

    def fail_run(backtest, error)
      backtest.update!(status: "failed", error: error.message.truncate(500), finished_at: Time.current)
      Rails.logger.error("Arena::BacktestJob backtest=#{backtest.id} failed: #{error.message}")
      Sentry.capture_exception(error, extra: { backtest_id: backtest.id }) if Sentry.initialized?
    end
  end
end
