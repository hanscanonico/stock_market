# frozen_string_literal: true

module Investments
  # The figures of a simulation at the current prices, from what it holds: nothing is simulated again.
  class LiveSimulation
    include SimulationFigures

    Holding = Data.define(:symbol, :invested, :shares, :closes_until) do
      def position_at(price) = Position.new(invested: invested.to_d, shares: shares.to_d, price: price)

      def split_since?(asset)
        asset.current_price_date > Date.iso8601(closes_until) &&
          asset.asset_values.splits.exists?(date: Date.iso8601(closes_until).next_day..)
      end
    end

    def self.verifier = Rails.application.message_verifier("live_simulation")

    # +results+ are pairs of an asset and its result. As floats, the numbers could round a cent away from the page's.
    def self.sign(results)
      verifier.generate(results.map do |asset, result|
        position = result[:position]
        [asset.symbol, position.invested.to_s, position.shares.to_s, asset.current_price_date&.iso8601]
      end)
    end

    # Nil once a share is no longer what it was.
    def self.build(signed)
      holdings = verifier.verified(signed)&.map { |values| Holding.new(*values) }
      new(holdings).then { |simulation| simulation if simulation.still_held? } if holdings
    end

    attr_reader :live_prices

    def initialize(holdings)
      @holdings = holdings
      @assets = Asset.where(symbol: holdings.map(&:symbol)).index_by(&:symbol).values_at(*holdings.map(&:symbol))
      @live_prices = LiveQuotes::PriceList.new(@assets.compact.uniq)
    end

    def still_held?
      @holdings.zip(@assets).all? do |holding, asset|
        asset&.current_price_date && holding.closes_until && !holding.split_since?(asset)
      end
    end

    def asset = @assets.first
    def comparison_asset = @assets.second
    def result = @result ||= figures(0).merge(comparison: (figures(1) if comparison_asset))

    private

    def figures(index)
      live = live_prices.price_of(@assets[index])
      price = live.ahead_of_closes? ? live.price : live.asset.current_price
      { final_price: price, **@holdings[index].position_at(price).figures }
    end
  end
end
