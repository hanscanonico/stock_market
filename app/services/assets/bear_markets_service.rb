# frozen_string_literal: true

module Assets
  # Every fall of 20% from a high, and where the index stood some months after the day it reached that 20%.
  class BearMarketsService
    include Callable
    include ArticleDataQueries

    MONTHS_AFTER = [6, 12, 36].freeze
    ENTRY = 0.8
    EXIT = 1.2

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
      @dates, @closes = contiguous_segments(closes_between(asset, @since, Date.current)).last&.transpose
      found = @dates ? bear_markets : []
      return if found.empty?

      Result.new(first_date: @dates.first, last_date: @dates.last, bear_markets: found,
                 horizons: MONTHS_AFTER.index_with { |months| horizon(found, months) })
    end

    def bear_markets
      found = []
      start = 0
      while (entry = fall_after(start))
        over = rise_after(entry)
        found << bear_market(start, entry, over)
        break unless over

        start = over
      end
      found
    end

    def fall_after(start)
      highest = 0
      (start...@closes.size).find { |index| @closes[index] <= (highest = [highest, @closes[index]].max) * ENTRY }
    end

    def rise_after(entry)
      lowest = @closes[entry]
      (entry...@closes.size).find { |index| @closes[index] >= (lowest = [lowest, @closes[index]].min) * EXIT }
    end

    def bear_market(start, entry, over)
      low = (entry..(over || (@closes.size - 1))).min_by { |index| @closes[index] }
      high = (start..entry).max_by { |index| @closes[index] }
      BearMarket.new(entered_on: @dates[entry], low_on: @dates[low], depth: change(high, low), over: over.present?,
                     changes: MONTHS_AFTER.index_with { |months| change_after(entry, months) })
    end

    def horizon(found, months)
      changes = found.filter_map { |bear_market| bear_market.changes[months] }
      usual = @dates.each_index.filter_map { |index| change_after(index, months) }
      Horizon.new(rises: changes.count(&:positive?), total: changes.size,
                  usual_rise_share: (usual.count(&:positive?) * 100.0 / usual.size if usual.any?))
    end

    # Nil until the prices reach the end of the window.
    def change_after(index, months)
      target = @dates[index] >> months
      return if target > @dates.last

      change(index, (@dates.bsearch_index { |date| date > target } || @dates.size) - 1)
    end

    def change(from, to) = ((@closes[to] / @closes[from]) - 1) * 100
  end
end
