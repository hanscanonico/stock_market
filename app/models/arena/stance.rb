# frozen_string_literal: true

module Arena
  # Whether a run on one asset held it at its last close, and since which trade; +since+ is nil before the first one.
  Stance = Data.define(:held, :since) do
    # +trade+ is the run's last one, from Backtest.with_last_trade.
    def self.after(trade)
      return new(held: false, since: nil) unless trade

      new(held: trade["side"] == "buy", since: Date.iso8601(trade["executed_on"]))
    end
  end
end
