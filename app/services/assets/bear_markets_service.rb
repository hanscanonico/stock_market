# frozen_string_literal: true

module Assets
  # Every fall of 20% from a high, and where the index stood some months after the day it reached that 20%.
  class BearMarketsService
    include Callable
    include ArticleDataQueries
    include ClosesAhead
    include FallsFromHighs

    MONTHS_AFTER = [6, 12, 36].freeze
    ENTRY = 0.8

    BearMarket = Data.define(:high_on, :entered_on, :low_on, :depth, :over, :changes)
    Horizon = Data.define(:rises, :total, :usual_rise_share)
    Result = Data.define(:first_date, :last_date, :last_close, :bear_markets, :high, :lowest_months, :horizons) do
      def last_fall = bear_markets.last
    end

    # +since+ must fall outside a bear market, or the first one found starts from too low a high.
    def initialize(symbol:, since:)
      @symbol = symbol
      @since = since
    end

    def call
      asset = find_assets([@symbol]).first
      cached("bear_markets", [asset], @symbol, @since) { compute(asset) } if asset
    end

    private

    def compute(asset)
      read(closes_since_last_hole(asset, from: @since))
      falls = @dates ? falls(to: ENTRY) : []
      return if falls.empty?

      found = falls.map { |fall| bear_market(fall) }
      Result.new(first_date: @dates.first, last_date: @dates.last, last_close: @closes.last, bear_markets: found,
                 high: last_high(falls.last), lowest_months: lowest_months(falls),
                 horizons: MONTHS_AFTER.index_with { |months| horizon(found, months) })
    end

    def bear_market(fall)
      BearMarket.new(high_on: @dates[fall.high], entered_on: @dates[fall.entry], low_on: @dates[fall.low],
                     depth: change(fall.high, fall.low), over: fall.over.present?,
                     changes: MONTHS_AFTER.index_with { |months| change_after(fall.entry, months) })
    end

    def horizon(found, months)
      changes = found.filter_map { |bear_market| bear_market.changes[months] }
      usual = @dates.each_index.filter_map { |index| change_after(index, months) }
      Horizon.new(rises: changes.count(&:positive?), total: changes.size,
                  usual_rise_share: (usual.count(&:positive?) * 100.0 / usual.size if usual.any?))
    end
  end
end
