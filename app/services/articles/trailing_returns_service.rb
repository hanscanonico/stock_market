# frozen_string_literal: true

module Articles
  # Price change over the last N years, all series measured to the same end date so they compare fairly.
  class TrailingReturnsService
    include Callable
    include ArticleDataQueries

    Cell = Data.define(:total, :annualized)
    Row = Data.define(:years, :cells)
    Result = Data.define(:as_of, :series, :rows) do
      # One row per asset: a phone shows a few periods side by side, not six assets.
      def by_asset? = series.size > rows.size
    end

    def initialize(symbols:, years:)
      @symbols = Array(symbols)
      @years = Array(years)
    end

    def call
      assets = find_assets(@symbols)
      return if assets.empty?

      cached("trailing_returns", assets, @symbols, @years) { compute(assets) }
    end

    private

    def compute(assets)
      as_of = assets.filter_map { |asset| latest_close(asset)&.first }.min
      return if as_of.nil?

      rows = @years.map do |years|
        Row.new(years: years, cells: assets.to_h { |asset| [asset.symbol, cell(asset, as_of, years)] })
      end
      Result.new(as_of: as_of, series: assets.map { |asset| series_for(asset) }, rows: rows)
    end

    def cell(asset, as_of, years)
      finish_date, finish = close_near(asset, as_of)
      start_date, start = close_near(asset, as_of.years_ago(years))
      return unless finish && start&.positive?

      growth = finish / start
      Cell.new(total: (growth - 1) * 100, annualized: annualized_percent(growth, start_date, finish_date))
    end
  end
end
