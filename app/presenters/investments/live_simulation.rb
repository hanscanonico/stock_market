# frozen_string_literal: true

module Investments
  # The figures of a simulation at the current prices, from what it holds: nothing is simulated again.
  class LiveSimulation
    Holding = Data.define(:symbol, :invested, :shares, :closes_until)

    def self.verifier = Rails.application.message_verifier("live_simulation")

    # +results+ are pairs of an asset and its result.
    def self.sign(results)
      verifier.generate(results.map do |asset, result|
        position = result[:position]
        [asset.symbol, position.invested.to_f, position.shares.to_f, asset.current_price_date&.iso8601]
      end)
    end

    # Nil once a newer close is stored: a split may have changed what a share is.
    def self.verified(signed)
      holdings = verifier.verified(signed)&.map { |values| Holding.new(*values) }
      new(holdings).then { |simulation| simulation if simulation.up_to_date? } if holdings
    end

    attr_reader :live_prices

    def initialize(holdings)
      @holdings = holdings
      found = Asset.where(symbol: holdings.map(&:symbol)).index_by(&:symbol)
      @assets = found.values_at(*holdings.map(&:symbol)).compact
      @live_prices = LiveQuotes::PriceList.new(@assets.uniq)
    end

    def up_to_date? = @assets.map { |asset| asset.current_price_date&.iso8601 } == @holdings.map(&:closes_until)

    def asset = @assets.first
    def comparison_asset = @assets.second
    def two_currencies? = asset.currency_or_usd != comparison_asset.currency_or_usd
    def live_price = live_prices.price_of(asset)
    def result = figures(0).merge(comparison: (figures(1) if comparison_asset))

    private

    def figures(index)
      holding = @holdings[index]
      live = live_prices.price_of(@assets[index])
      price = live.ahead_of_closes? ? live.price : live.asset.current_price
      { final_price: price, **Position.new(invested: holding.invested, shares: holding.shares, price: price).figures }
    end
  end
end
