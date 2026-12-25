# frozen_string_literal: true

module RecordDays
  # A coin trades every day, so its month has 30 of them.
  Coin = Data.define(:symbol, :name) do
    def kind = :coin
    def from = nil
    def market = Markets::TradingDays::INDEX
    def market_name = "S&P 500"
    def month = 30
  end

  Coin::ALL = [Coin.new(symbol: "BTC-USD", name: "Bitcoin"), Coin.new(symbol: "ETH-USD", name: "Ethereum")].freeze
end
