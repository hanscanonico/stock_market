# frozen_string_literal: true

module Arena
  module Replay
    # Currencies::ConverterService.rate_on read from preloaded pair bars: the same pair order, the newest positive
    # close on or before the day, no age limit.
    class FxRates
      Quote = Struct.new(:dates, :closes, :inverted, keyword_init: true)

      def initialize(currencies, ends_on:)
        @quotes = (currencies - ["USD"]).index_with do |currency|
          Assets::ForeignExchange.pairs_between(from: currency, to: "USD").map do |pair, inverted|
            dates, closes = pair.asset_values.on_or_before(ends_on).where("close > 0").order(:date)
                                .pluck(:date, :close).transpose
            Quote.new(dates: dates || [], closes: closes || [], inverted: inverted)
          end
        end
      end

      def rates(currencies, on:)
        currencies.index_with { |currency| rate(currency, on) }
      end

      private

      def rate(currency, on)
        return 1.0 if currency == "USD"

        @quotes.fetch(currency, []).each do |quote|
          index = quote.dates.bsearch_index { |date| date > on } || quote.dates.size
          next if index.zero?

          close = quote.closes[index - 1].to_f
          return quote.inverted ? 1.0 / close : close
        end
        nil
      end
    end
  end
end
