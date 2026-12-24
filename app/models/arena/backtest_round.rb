# frozen_string_literal: true

module Arena
  # A replayed round; trades are stored inline as JSON. The last round of a run may still be open, valued at its
  # final day.
  class BacktestRound < ApplicationRecord
    belongs_to :backtest, class_name: "Arena::Backtest", foreign_key: :arena_backtest_id, inverse_of: :rounds

    enum :status, Round::STATUSES.index_with { |status| status }, prefix: true

    # A test can stop before the planned end of its last round, which is valued on that day.
    def closed_on = [ends_on, backtest.data_through].compact.min

    def to_param
      position.to_s
    end
  end
end
