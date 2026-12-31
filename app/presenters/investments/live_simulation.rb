# frozen_string_literal: true

module Investments
  # The figures of a simulation at the current prices, from what it holds: nothing is simulated again.
  class LiveSimulation
    include SimulationFigures

    Holding = Data.define(:symbol, :invested, :shares, :purchases, :started_on, :splits, :waiting) do
      def figures_at(price)
        { **Position.new(invested: invested.to_d, shares: shares.to_d, price: price).figures,
          investment_count: purchases, start_date: Date.iso8601(started_on),
          waiting: (WaitingPlanService::Holding.new(*waiting.map(&:to_d)) if waiting) }
      end
    end

    def self.verifier = Rails.application.message_verifier("simulated_holdings")

    # As floats, the numbers could round a cent away from the page's.
    def self.sign(page)
      holdings = page.sides.map do |side|
        position, waiting = side.result.values_at(:position, :waiting)
        [side.asset.symbol, position.invested.to_s, position.shares.to_s, side.result[:investment_count],
         side.result[:start_date].iso8601, side.asset.asset_values.splits.count,
         ([waiting.shares, waiting.cash].map(&:to_s) if waiting)]
      end
      verifier.generate([page.amount.to_s, page.frequency, holdings, page.after_inflations.any?])
    end

    # Nil once a split is stored, whatever its day: a share is no longer what it was.
    def self.build(signed)
      amount, frequency, holdings, inflation_shown = verifier.verified(signed)
      return unless holdings

      simulation = new(amount: amount.to_d, frequency: frequency, holdings: holdings.map { Holding.new(*it) },
                       inflation_shown: inflation_shown)
      simulation if simulation.still_held?
    end

    attr_reader :amount, :frequency, :live_prices

    # +inflation_shown+ tells a page that has the notes of the figures after inflation, their source among them.
    def initialize(amount:, frequency:, holdings:, inflation_shown: false)
      @amount = amount
      @frequency = frequency
      @holdings = holdings
      @inflation_shown = inflation_shown
      @assets = Asset.where(symbol: holdings.map(&:symbol)).index_by(&:symbol).values_at(*holdings.map(&:symbol))
      @live_prices = LiveQuotes::PriceList.new(@assets.compact, extended_hours: false)
    end

    def still_held?
      @holdings.zip(@assets).all? do |holding, asset|
        asset&.current_price && asset.asset_values.splits.count == holding.splits
      end
    end

    # Only those that run up to today are followed.
    def ended_on = nil

    def asset = @assets.first
    def comparison_asset = @assets.second
    def result = @result ||= figures(0).merge(comparison: (figures(1) if comparison_asset))

    private

    def after_inflation(...) = (super if @inflation_shown)

    def figures(index)
      live = live_prices.price_of(@assets[index])
      @holdings[index].figures_at(live.ahead_of_closes? ? live.price : live.asset.current_price)
    end
  end
end
