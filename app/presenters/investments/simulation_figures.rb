# frozen_string_literal: true

module Investments
  # What the page of a simulation and its updates show alike.
  module SimulationFigures
    # One of the two assets, with what the same amounts became in it. +live+ is its price, if its value uses it.
    # +after_inflation+ is nil in a currency without consumer prices.
    Side = Data.define(:asset, :result, :live, :after_inflation)

    # From here up, amounts are written without cents.
    WHOLE_FROM = 1_000

    def once? = frequency == "once"
    def compared? = result[:comparison].present?
    def two_currencies? = compared? && asset.currency_or_usd != comparison_asset.currency_or_usd
    def starts_apart? = compared? && result[:start_date] != result[:comparison][:start_date]

    def sides
      @sides ||= [side(asset, result), (side(comparison_asset, result[:comparison]) if compared?)].compact
    end

    # In percent, what waiting for a fall before each purchase of a plan would have changed.
    def waiting_change
      waiting, worth, price = result.values_at(:waiting, :final_value, :final_price)
      ((waiting.worth(price) / worth) - 1) * 100 if waiting && worth.positive?
    end

    def after_inflation? = sides.any?(&:after_inflation)

    # Those in a currency without consumer prices, once the dollar's are stored.
    def without_inflation
      price_index("USD") ? sides.reject { PriceIndex::SERIES.key?(it.asset.currency) } : []
    end

    def ranked_sides = sides.sort_by.with_index { |side, index| [-side.result[:gain_loss_percent], index] }

    # The newest day, with the amounts written around the chart. One of two that is no longer quoted has no such day.
    def chart_end
      days = sides.filter_map { it.live&.date }
      return {} if days.empty? || days.max > days.min + SimulationCalculatorService::LONGEST_CLOSURE

      worth, compared = sides.map { it.result[:final_value].to_f }
      amounts = { cumulative_invested: result[:total_invested].to_f, portfolio_value: worth, compared_value: compared }
      { date: days.max.iso8601, amounts: amounts.compact }
    end

    private

    # No live price on the day of a split: the shares keep their last close, on another scale than the current price.
    def side(asset, result)
      live = live_prices.price_of(asset)
      Side.new(asset: asset, result: result, live: (live if live&.price == result[:final_price]),
               after_inflation: after_inflation(asset, result))
    end

    # Purchases a month or a year apart, from the first: those of SimulationCalculatorService, by month.
    def after_inflation(asset, result)
      index = price_index(asset.currency) or return
      start, count = result.values_at(:start_date, :investment_count)
      step = SimulationCalculatorService::MONTHS_APART.fetch(frequency.to_sym, 0)
      AfterInflation.of(index: index, amount: amount.to_f, purchases: Array.new(count) { start >> (it * step) },
                        valued_on: ended_on || Date.current, value: result[:final_value].to_f)
    end

    def price_index(currency)
      @price_indexes ||= {}
      @price_indexes.fetch(currency) { @price_indexes[currency] = PriceIndex.for(currency) }
    end
  end
end
