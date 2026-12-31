# frozen_string_literal: true

module StockFalls
  class IndexPage
    STOCKS = "SPY"
    MARKETS = { treasuries: "TLT", gold: "GLD", euro: "EURUSD=X", bitcoin: "BTC-USD", cac40: "^FCHI" }.freeze
    # The gold fund's first full month.
    SINCE = Date.new(2004, 12, 1)
    YEARS = [3, 5, 10, 20].freeze

    Rises = Data.define(:count, :total)

    def self.build = new

    delegate :last_month, to: :result, allow_nil: true

    def last_date = last_month&.end_of_month

    def any? = result.present?
    def columns = { stocks: STOCKS, **MARKETS }
    def markets = MARKETS
    def years = YEARS
    def falls = result.falls.reverse
    def correlations(symbol) = result.correlations.fetch(symbol)

    def rises
      @rises ||= MARKETS.transform_values do |symbol|
        changes = changes_of(symbol)
        Rises.new(count: changes.count(&:positive?), total: changes.size)
      end
    end

    def bitcoin_later? = rises[:bitcoin].total.between?(1, falls.size - 1)

    # The average change of each market over those months, but for a market without prices then.
    def chart
      return if falls.empty?

      averages = columns.transform_values { |symbol| changes_of(symbol) }.compact_blank
      Charts::Columns.new(averages.transform_values { |changes| [(changes.sum / changes.size).round(1)] })
    end

    private

    # As the table shows them, so that a reader who counts or averages finds the same.
    def changes_of(symbol) = result.falls.filter_map { |fall| fall.changes[symbol]&.round(1) }

    def result
      @result ||= Assets::FallingMonthsService.call(symbol: STOCKS, others: MARKETS.values, since: SINCE, years: YEARS)
    end
  end
end
