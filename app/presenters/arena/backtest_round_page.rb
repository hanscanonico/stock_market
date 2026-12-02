# frozen_string_literal: true

module Arena
  class BacktestRoundPage
    Trade = Data.define(:executed_on, :symbol, :side, :shares, :price, :cash_delta, :fee)

    def self.build(token:, position:)
      backtest = Backtest.find_by!(token: token)
      new(backtest: backtest, round: backtest.rounds.find_by!(position: position))
    end

    def initialize(backtest:, round:)
      @backtest = backtest
      @round = round
    end

    attr_reader :backtest, :round

    def trades
      @round.trades.map do |trade|
        Trade.new(executed_on: Date.iso8601(trade["executed_on"]), symbol: trade["symbol"], side: trade["side"],
                  shares: trade["shares"].to_d, price: trade["price"].to_d, cash_delta: trade["cash_delta"].to_d,
                  fee: trade["fee"].to_d)
      end
    end

    def previous_position
      @round.position - 1 if @round.position > 1
    end

    def next_position
      @round.position + 1 if @round.position < @backtest.rounds.maximum(:position)
    end
  end
end
