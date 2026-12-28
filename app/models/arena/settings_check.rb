# frozen_string_literal: true

module Arena
  # A user's own test, run again with each number of its rules moved. +runs+ fills up one version at a time.
  class SettingsCheck < ApplicationRecord
    MAX_DURATION = 30.minutes
    # A restart can lose the job. Longer than the slowest replay (~20 min) after the one it may wait for.
    STALLED_AFTER = 45.minutes
    # In parts of the test's days. The result of a version that waits longer for the prices it needs says more about
    # that wait, which it spends in cash, than about its number.
    LONGEST_WAIT = 0.02

    # +ready_on+ is the first day with enough prices to fill its places, nil if none is known.
    Run = Data.define(:setting, :step, :final_value, :ready_on) do
      def self.read(row)
        setting = Setting.new(**row.slice("indicator", "field", "value").symbolize_keys) if row["step"]
        new(setting: setting, step: row["step"], final_value: row["final_value"], ready_on: row["ready_on"]&.to_date)
      end

      def became = final_value&.round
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

    def add(setting, step, final_value, ready_on: nil)
      update!(runs: [*runs, { **setting.to_h, step: step, final_value: final_value.round(2).to_f, ready_on: ready_on }])
    end

    # Nil until every version has run, or if none can be compared.
    def test
      return unless status_succeeded?

      SettingTest.build(backtest, waits.map { |run, days| days > allowed_wait ? run.with(final_value: nil) : run })
    end

    # Of the versions compared, in days.
    def longest_wait = waits.values.reject { |days| days > allowed_wait }.max.to_i
    def nothing_to_compare? = status_succeeded? && missing.empty? && test.nil?

    private

    def read_runs = runs.map { |row| Run.read(row) }

    def allowed_wait = (backtest.data_through - backtest.starts_on) * LONGEST_WAIT

    # { run => how many days later than the test itself it could start }
    def waits
      runs = read_runs
      own = runs.first.ready_on
      runs.index_with { |run| own ? (run.ready_on&.-(own) || Float::INFINITY) : 0 }
    end
  end
end
