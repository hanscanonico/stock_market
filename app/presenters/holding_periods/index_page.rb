# frozen_string_literal: true

module HoldingPeriods
  class IndexPage
    include BothIndexes

    YEARS = [1, 5, 10, 15, 20].freeze
    HEADLINE_YEARS = 10
    # Not C40.PA, a fund of the same house that follows the CAC 40 ESG, a filtered index.
    CAC40_FUND = "CAC.PA"
    # The drawing is taller than that of the other charts.
    MOST_STEPS = 7
    STUDIES = { "S&P 500" => { symbol: "^SP500TR", currency: "USD" },
                "CAC 40" => { symbol: CAC40_FUND, currency: "EUR", earlier: Cac40GrossReturn::CLOSES } }.freeze

    # +real+ is the result after inflation, worked out with +prices+, the consumer prices of the index's currency.
    Index = Data.define(:name, :symbol, :result, :prices, :real) do
      delegate :rows, to: :result

      def headline = rows.find { |row| row.years == HEADLINE_YEARS }
      def real_row(row) = real&.rows&.find { it.years == row.years }

      def chart
        returns = rows.to_h { [it.years, [it.worst.yearly, it.best.yearly, it.median]] }
        Charts::Ranges.new(returns, most_steps: MOST_STEPS)
      end
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # The share picture reads the first index alone, without the figures after inflation.
    def indexes = @indexes ||= super.map { |index| with_inflation(index) }

    def last_date = indexes.map { |index| index.result.last_month }.max&.end_of_month

    # The one shown after inflation while the dollar alone has consumer prices.
    def deflated = indexes.find(&:real)

    def skipped_months
      months = deflated.real.first_month..deflated.real.last_month
      deflated.prices.skipped_months.select { months.cover?(it) }
    end

    private

    def with_inflation(index)
      prices = PriceIndex.for(STUDIES.dig(index.name, :currency))
      index.with(prices: prices, real: (study(index.name, index: prices) if prices))
    end

    def sp500 = Index.new(name: "S&P 500", symbol: "^GSPC", result: study("S&P 500"), prices: nil, real: nil)
    def cac40 = Index.new(name: "CAC 40", symbol: "^FCHI", result: study("CAC 40"), prices: nil, real: nil)

    def study(name, **)
      Assets::HoldingPeriodsService.call(**STUDIES.fetch(name).except(:currency), years: YEARS, **)
    end
  end
end
