# frozen_string_literal: true

module Markets
  # What stocks, bonds, commodities, crypto, yields and currencies did over one calendar year.
  class YearService
    include Callable
    include CachedRead

    # The first full year of XLC, the youngest fund below.
    FIRST_YEAR = 2019
    GROUPS = {
      us_stocks: %w[^GSPC ^SP500TR ^DJI ^IXIC ^RUT],
      sectors: %w[XLB XLC XLE XLF XLI XLK XLP XLRE XLU XLV XLY],
      world: %w[EFA EEM],
      bonds: %w[AGG SHY TLT LQD HYG],
      commodities: %w[GC=F SI=F HG=F CL=F NG=F],
      crypto: %w[BTC-USD ETH-USD],
      yields: %w[^IRX ^FVX ^TNX ^TYX],
      currencies: %w[EURUSD=X GBPUSD=X USDJPY=X]
    }.freeze
    FUNDS = %i[sectors world bonds].freeze
    # The last session of a year is at most this many days before January 1.
    HOLIDAY_DAYS = 7

    Row = Data.define(:symbol, :first_date, :last_date, :close, :change)
    Group = Data.define(:key, :first_date, :last_date, :rows) do
      # Their closes are adjusted for what they paid out, so an old one is not the price of the day.
      def funds? = FUNDS.include?(key)
      def dates = { first: first_date, last: last_date }
    end
    CACHED_SHAPE = [Row, Group].map(&:members).freeze

    def self.years
      latest_year = Assets::UsSession.new.date&.year
      latest_year ? (FIRST_YEAR..latest_year).to_a : []
    end

    # A year is finished once a sync that ran after it has brought its last session.
    def self.finished?(year)
      synced_year = Assets::UsSession.last_sync_finished_at&.year
      synced_year.present? && synced_year > year
    end

    def initialize(year:)
      @year = year
    end

    def call
      cache_read("market_year", fingerprint, @year, GROUPS, CACHED_SHAPE, skip_store_if: :empty?.to_proc) do
        GROUPS.filter_map { |key, symbols| group(key, symbols) }
      end
    end

    private

    def assets
      @assets ||= Asset.where(symbol: GROUPS.values.flatten).index_by(&:symbol)
    end

    def fingerprint
      prints = assets.values.map(&:cache_fingerprint)
      Digest::SHA256.hexdigest(prints.sort.join("+")) if prints.any? && prints.all?
    end

    def group(key, symbols)
      rows = symbols.filter_map { |symbol| row(symbol, key) }
      first_date = most_shared(rows.map(&:first_date))
      rows = rows.select { |row| row.first_date == first_date }
      return if rows.empty?

      rows = rows.sort_by { |row| -row.change } unless key == :yields
      Group.new(key: key, first_date: first_date, last_date: most_shared(rows.map(&:last_date)), rows: rows)
    end

    def most_shared(dates) = dates.tally.max_by { |date, count| [count, date] }&.first

    def row(symbol, key)
      id = assets[symbol]&.id
      first = first_closes[id]
      last = last_closes[id]
      return unless first && last && first.close.positive?

      Row.new(symbol: symbol, first_date: first.date, last_date: last.date, close: last.close.to_f,
              change: (key == :yields ? last.close - first.close : ((last.close / first.close) - 1) * 100).to_f)
    end

    def first_closes
      @first_closes ||= newest_closes((new_year - HOLIDAY_DAYS)...new_year)
    end

    def last_closes
      @last_closes ||= begin
        last_day = [new_year.end_of_year, Date.current].min
        newest_closes([new_year, last_day - Asset::STALE_AFTER_DAYS].max..last_day)
      end
    end

    def new_year = Date.new(@year, 1, 1)

    def newest_closes(dates)
      Assets::Value.where(asset_id: assets.values.map(&:id), date: dates)
                   .select("DISTINCT ON (asset_id) asset_id, date, close")
                   .reorder(:asset_id, date: :desc)
                   .index_by(&:asset_id)
    end
  end
end
