# frozen_string_literal: true

module Articles
  # Latest close per series with its value a year earlier and its 52-week closing range.
  class SnapshotService
    include Callable
    include ArticleDataQueries

    Row = Data.define(:series, :date, :close, :year_ago, :low, :high)
    Result = Data.define(:as_of, :rows)

    def initialize(symbols:)
      @symbols = Array(symbols)
    end

    def call
      assets = find_assets(@symbols)
      return if assets.empty?

      cached("snapshot", assets, @symbols) { compute(assets) }
    end

    private

    def compute(assets)
      rows = assets.filter_map { |asset| row(asset) }
      Result.new(as_of: rows.map(&:date).max, rows: rows) if rows.any?
    end

    def row(asset)
      date, close = latest_close(asset)
      return unless date

      low, high = asset.asset_values.where(date: date.years_ago(1)..date)
                       .pick(Arel.sql("MIN(close)"), Arel.sql("MAX(close)"))
      Row.new(series: series_for(asset), date: date, close: close,
              year_ago: close_on_or_before(asset, date.years_ago(1))&.last, low: low.to_f, high: high.to_f)
    end
  end
end
