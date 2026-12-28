# frozen_string_literal: true

module Arena
  # Queues the check of a user's test, or returns the one it already has. Nil when the test can't be checked, or while
  # another of their checks runs.
  class SettingsCheckStartService
    include Callable

    # Lets the result page subscribe to the check's broadcast first.
    START_DELAY = 3.seconds

    def initialize(backtest:)
      @backtest = backtest
      @user = backtest.user
    end

    # Serializes a user's requests, so a double click cannot queue two checks.
    def call
      queued = @user.with_lock do
        @backtest.reload_settings_check # the caller may have read it before another request started one
        next existing if existing&.in_progress? || existing&.test
        next unless SettingsCheck.possible?(@backtest)
        next if SettingsCheck.in_progress.joins(:backtest).exists?(arena_backtests: { user_id: @user.id })

        start
      end
      SettingsCheckJob.set(wait: START_DELAY).perform_later(queued) if @started
      queued
    end

    private

    def existing = @backtest.settings_check

    def start
      check = existing || @backtest.build_settings_check
      runs = check.updated_at&.today? ? check.runs : [] # goes on from where it stopped, on the same day's prices
      check.update!(status: "running", runs: runs, updated_at: Time.current)
      @started = true
      check
    end
  end
end
