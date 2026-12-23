# frozen_string_literal: true

module Arena
  # What a ready-made strategy made on one asset with a stop-loss or a trailing stop, or with neither.
  class StopLossResult < ApplicationRecord
    include StudyResult

    KINDS = %i[stop_loss trailing_stop].freeze
    LEVELS = [5, 10, 20].freeze # in percent
    LIMITS = KINDS.product(LEVELS).freeze
    FILE_COLUMNS = { "stop_loss_pct" => :stop_loss, "trailing_stop_pct" => :trailing_stop,
                     "worst_drop_pct" => :max_drawdown_pct }.freeze

    def self.due_examples
      done = KINDS.map { |kind| renewed.complete_tests(kind).keys }.reduce(:&)
      examples.reject { |example| done.include?(example.key.values) }
    end

    # { [key, symbol] => { limit => result } }, for the tests run without a limit and at each level of +kind+.
    def self.complete_tests(kind)
      needed = [nil, *LEVELS.map { |level| [kind, level] }]
      tests.transform_values { |results| results.index_by(&:limit) }
           .select { |_, results| needed.all? { |limit| results.key?(limit) } }
    end

    # Such as [:stop_loss, 10], or nil.
    def limit
      KINDS.filter_map { |kind| [kind, self[kind]] if self[kind] }.first
    end
  end
end
