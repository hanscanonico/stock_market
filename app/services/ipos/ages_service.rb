# frozen_string_literal: true

module Ipos
  # What a buyer at the first close of each stock of IpoList had at each later session, dividends included, next to
  # the same days in an S&P 500 fund.
  class AgesService
    include Callable
    include CachedUntilStockSync

    # Its stored closes take in dividends, as those of the stocks do.
    INDEX = "SPY"
    # Five years of sessions: the longest period counted, and the oldest a stock can be to be set beside the others.
    LONGEST = 1_260
    # Floats under names of their own: under a column's name, a value takes that column's decimal type.
    BAR_COLUMNS = [:date, Arel.sql("close::float8 AS close_value"), Arel.sql("coalesce(dividends, 0)::float8 AS paid"),
                   Arel.sql("coalesce(stock_splits, 0)::float8 AS split")].freeze

    # +growth+ and +index_growth+: what 1 became at each session from the first close, up to LONGEST sessions later.
    Listing = Data.define(:entry, :first_close, :growth, :index_growth, :age, :last_date, :last_growth,
                          :last_index_growth, :lowest) do
      delegate :symbol, :first_day, :offer, :direct?, :listed_as, to: :entry

      def at(sessions) = growth[sessions]
      def index_at(sessions) = index_growth[sessions]
      def followed? = age < LONGEST
    end

    def call
      cache_until_stock_sync("ipo_ages", IpoList::DIGEST) do
        IpoList::ENTRIES.values.filter_map { |entry| listing(entry) }
      end
    end

    private

    def listing(entry)
      bars = bars_of(asset_ids[entry.symbol], entry.first_day)
      return if bars.empty? || bars.first.first != entry.first_day

      days, closes = bars.transpose
      index_growth = index_growth(days) or return
      growth = closes.map { it / closes.first }
      Listing.new(entry: entry, first_close: QuotedClose.on(bars.reverse, entry.first_day).round(2),
                  growth: kept(growth), index_growth: kept(index_growth), age: bars.size - 1, last_date: days.last,
                  last_growth: growth.last, last_index_growth: index_growth.last, lowest: growth.drop(1).min)
    end

    def bars_of(asset_id, from)
      Assets::Value.where(asset_id: asset_id, date: from..).order(:date).pluck(*BAR_COLUMNS)
    end

    # Six digits keep the cached value small and every figure shown.
    def kept(growth) = growth.first(LONGEST + 1).map { it.round(6) }

    # nil while the index has no close on or before the first day.
    def index_growth(days)
      closes = days.map { index_close_on(it) }
      closes.map { it / closes.first } if closes.all?
    end

    def index_close_on(day)
      place = (index_bars.bsearch_index { it.first > day } || index_bars.size) - 1
      index_bars[place].second unless place.negative?
    end

    def index_bars
      @index_bars ||= bars_of(asset_ids[INDEX], IpoList::ENTRIES.values.map(&:first_day).min - 7)
    end

    def asset_ids
      @asset_ids ||= Asset.where(symbol: [*IpoList::ENTRIES.keys, INDEX]).pluck(:symbol, :id).to_h
    end
  end
end
