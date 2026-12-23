# frozen_string_literal: true

module Arena
  # What a ready-made strategy made on one asset with a stop-loss, or without one when +stop_loss+ is nil.
  class StopLossResult < ApplicationRecord
    LEVELS = [5, 10, 20].freeze # in percent
    RENEW_AFTER = 6.days # the planning job runs daily, so each test is renewed once a week

    # The tests on a single asset, whose replays take seconds.
    def self.examples = Example.all.select(&:symbol)

    def self.due_examples
      renewed = where(created_at: RENEW_AFTER.ago..).distinct.pluck(:example_key, :example_symbol)
      examples.reject { |example| renewed.include?(example.key.values) }
    end

    # { [key, symbol] => { stop_loss => result } }, for the tests that have all their results.
    def self.complete_tests
      all.group_by { |result| [result.example_key, result.example_symbol] }
         .transform_values { |results| results.index_by(&:stop_loss) }
         .select { |_, results| [nil, *LEVELS].all? { |level| results.key?(level) } }
    end

    # Compared to the dollar, as shown.
    def became = final_value.round
  end
end
