# frozen_string_literal: true

module Arena
  # A user's own test, run again with each number of its rules moved. +runs+ fills up one version at a time.
  class SettingsCheck < ApplicationRecord
    MAX_DURATION = 30.minutes
    # A restart can lose the job. Longer than the slowest replay (~20 min) after the one it may wait for.
    STALLED_AFTER = 45.minutes

    Run = Data.define(:setting, :step, :final_value) do
      def self.read(row)
        setting = Setting.new(**row.slice("indicator", "field", "value").symbolize_keys) if row["step"]
        new(setting: setting, step: row["step"], final_value: row["final_value"])
      end

      def became = final_value.round
    end

    belongs_to :backtest, class_name: "Arena::Backtest", foreign_key: :arena_backtest_id, inverse_of: :settings_check

    enum :status, %w[running succeeded failed].index_by(&:itself), prefix: true

    scope :in_progress, -> { status_running.where(updated_at: STALLED_AFTER.ago..) }

    # The test itself first: an older result may have seen other prices than the versions will.
    def self.versions_of(backtest)
      moved = Setting.versions_in(backtest.config)
      moved.any? ? [[nil, nil], *moved] : []
    end

    def self.possible?(backtest) = versions_of(backtest).any? && fits?(backtest)

    # Each version takes about as long as the test did.
    def self.fits?(backtest)
      took = backtest.finished_at - (backtest.started_at || backtest.finished_at)
      took * versions_of(backtest).size <= MAX_DURATION
    end

    def in_progress?
      status_running? && updated_at >= STALLED_AFTER.ago
    end

    def versions = self.class.versions_of(backtest)
    def missing = versions - read_runs.map { |run| [run.setting, run.step] }

    def add(setting, step, final_value)
      update!(runs: [*runs, { **setting.to_h, step: step, final_value: final_value.round(2).to_f }])
    end

    # Nil until every version has run.
    def test
      SettingTest.build(backtest, read_runs) if status_succeeded?
    end

    private

    def read_runs = runs.map { |row| Run.read(row) }
  end
end
