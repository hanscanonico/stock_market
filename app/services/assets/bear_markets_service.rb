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

    BearMarket = Data.define(:entered_on, :low_on, :depth, :over, :changes)
    Horizon = Data.define(:rises, :total, :usual_rise_share)
    Result = Data.define(:first_date, :last_date, :bear_markets, :horizons)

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
      @dates, @closes = closes_since_last_hole(asset, from: @since).transpose
      found = @dates ? falls(to: ENTRY).map { |fall| bear_market(fall) } : []
      return if found.empty?

      Result.new(first_date: @dates.first, last_date: @dates.last, bear_markets: found,
                 horizons: MONTHS_AFTER.index_with { |months| horizon(found, months) })
    end

    def bear_market(fall)
      BearMarket.new(entered_on: @dates[fall.entry], low_on: @dates[fall.low], depth: change(fall.high, fall.low),
                     over: fall.over.present?,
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
