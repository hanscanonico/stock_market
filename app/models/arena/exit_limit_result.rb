# frozen_string_literal: true

module Arena
  # What a ready-made strategy made on one asset with a limit that sells at a loss or a gain, or without any.
  class ExitLimitResult < ApplicationRecord
    include StudyResult

    LEVELS = { stop_loss: [5, 10, 20], trailing_stop: [5, 10, 20], take_profit: [10, 20, 50] }.freeze # in percent
    KINDS = LEVELS.keys.freeze
    LIMITS = LEVELS.flat_map { |kind, levels| [kind].product(levels) }.freeze

    def self.due_examples
      done = KINDS.map { |kind| renewed.complete_tests(kind).keys }.reduce(:&)
      examples.reject { |example| done.include?(example.key.values) }
    end

    # { [key, symbol] => { limit => result } }, for the tests run without a limit and at each level of +kind+.
    def self.complete_tests(kind)
      needed = [nil, *LEVELS.fetch(kind).map { |level| [kind, level] }]
      tests.transform_values { |results| results.index_by(&:limit) }
           .select { |_, results| needed.all? { |limit| results.key?(limit) } }
    end

    # Such as [:stop_loss, 10], or nil.
    def limit
      KINDS.filter_map { |kind| [kind, self[kind]] if self[kind] }.first
    end
  end
end
