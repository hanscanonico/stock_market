# frozen_string_literal: true

module Arena
  # Whether a run on one asset held it at its last close, and since which trade; +since+ is nil before the first one.
  Stance = Data.define(:held, :since) do
    # Keyed by backtest id. A continuous run books every trade in a single round.
    def self.of(backtests)
      BacktestRound.where(arena_backtest_id: backtests.map(&:id))
                   .pluck(:arena_backtest_id, Arel.sql("trades -> -1"))
                   .to_h { |id, trade| [id, after(trade)] }
    end

    def self.after(trade)
      return new(held: false, since: nil) unless trade

      new(held: trade["side"] == "buy", since: Date.iso8601(trade["executed_on"]))
    end
  end
end
