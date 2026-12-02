# frozen_string_literal: true

module Arena
  # A replayed round; trades are stored inline as JSON. The last round of a run may still be open, valued at its
  # final day.
  class BacktestRound < ApplicationRecord
    belongs_to :backtest, class_name: "Arena::Backtest", foreign_key: :arena_backtest_id, inverse_of: :rounds

    enum :status, Round::STATUSES.index_with { |status| status }, prefix: true

    def to_param
      position.to_s
    end
  end
end
