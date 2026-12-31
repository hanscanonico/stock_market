# frozen_string_literal: true

module Assets
  # What the price of an asset did in each calendar year.
  class YearlyReturns
    LEAST_FULL_YEARS = 3
    # Their stored closes are adjusted for the dividends since.
    PAYING_DIVIDENDS = %w[stock etf].freeze

    delegate :as_of, :series, :full_years, :best, :worst, :positive_count, to: :@result
    attr_reader :asset, :rows

    # Nil where a year in % would mean little: a yield, a volatility index, a price that was zero or a short history.
    def self.for(asset, current:)
      return unless Highlights.bought?(asset)

      result = Articles::CalendarReturnsService.call(symbol: asset.symbol)
      new(asset, result, current: current) if result && result.full_years.size >= LEAST_FULL_YEARS && drawable?(result)
    end

    def self.drawable?(result) = Charts::GrowthColumns.fit?(result.rows.map(&:change))
    private_class_method :drawable?

    # The last year of an asset that is no longer quoted has no rest to come.
    def initialize(asset, result, current:)
      @asset = asset
      @result = result
      @rows = current ? result.rows : result.full_years
    end

    def dividends? = PAYING_DIVIDENDS.include?(asset.category)
    def chart = @chart ||= Charts::GrowthColumns.new(rows.index_with { |row| [row.change] })
  end
end
