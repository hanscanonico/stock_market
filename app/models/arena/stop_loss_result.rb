# frozen_string_literal: true

module Arena
  # What a ready-made strategy made on one asset with a stop-loss or a trailing stop, or with neither.
  class StopLossResult < ApplicationRecord
    KINDS = %i[stop_loss trailing_stop].freeze
    LEVELS = [5, 10, 20].freeze # in percent
    LIMITS = KINDS.product(LEVELS).freeze
    RENEW_AFTER = 6.days # the planning job runs daily, so each test is renewed once a week

    # The tests on a single asset, whose replays take seconds.
    def self.examples = Example.all.select(&:symbol)

    def self.due_examples
      renewed = KINDS.map { |kind| where(created_at: RENEW_AFTER.ago..).complete_tests(kind).keys }.reduce(:&)
      examples.reject { |example| renewed.include?(example.key.values) }
    end

    # { [key, symbol] => { limit => result } }, for the tests run without a limit and at each level of +kind+.
    def self.complete_tests(kind)
      needed = [nil, *LEVELS.map { |level| [kind, level] }]
      all.group_by { |result| [result.example_key, result.example_symbol] }
         .transform_values { |results| results.index_by(&:limit) }
         .select { |_, results| needed.all? { |limit| results.key?(limit) } }
    end

    # Such as [:stop_loss, 10], or nil.
    def limit
      KINDS.filter_map { |kind| [kind, self[kind]] if self[kind] }.first
    end

    # Compared to the dollar, as shown.
    def became = final_value.round
  end
end
