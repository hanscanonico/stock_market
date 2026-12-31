# frozen_string_literal: true

module Assets
  class YearlyReturns
    LEAST_FULL_YEARS = 3
    # Their stored closes are adjusted for the dividends since.
    PAYING_DIVIDENDS = %w[stock etf].freeze

    delegate :series, :full_years, :best, :worst, :positive_count, to: :@result
    attr_reader :asset, :rows, :as_of

    # Nil where a year in % would mean little: a yield, a volatility index, a price that was zero or a short history.
    def self.for(asset)
      return unless Highlights.bought?(asset)

      result = Articles::CalendarReturnsService.call(symbol: asset.symbol)
      new(asset, result, current: !asset.retired? && asset.recently_priced?) if result && drawable?(result)
    end

    def self.drawable?(result)
      result.full_years.size >= LEAST_FULL_YEARS && Charts::GrowthColumns.fit?(result.rows.map(&:change))
    end
    private_class_method :drawable?

    # The last year of an asset that is no longer quoted has no rest to come.
    def initialize(asset, result, current:)
      @asset = asset
      @result = result
      @rows = current ? result.rows : result.full_years
      @as_of = current ? result.as_of : Date.new(rows.last.year).end_of_year
    end

    # An index counts points.
    def currency = (asset.currency_or_usd unless asset.category == "index")
    def dividends? = PAYING_DIVIDENDS.include?(asset.category)
    def chart = @chart ||= Charts::GrowthColumns.new(rows.index_with { |row| [row.change] })
  end
end
