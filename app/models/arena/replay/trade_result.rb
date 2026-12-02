# frozen_string_literal: true

module Arena
  module Replay
    TradeResult = Data.define(:executed_on, :asset_id, :symbol, :side, :shares, :price, :cash_delta, :fee) do
      def self.from(trade)
        new(**trade.attributes.symbolize_keys.slice(*members - [:symbol]), symbol: trade.asset.symbol)
      end
    end
  end
end
