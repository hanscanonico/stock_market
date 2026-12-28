# frozen_string_literal: true

module HoldingPeriods
  class IndexPage
    YEARS = [1, 5, 10, 15, 20].freeze
    HEADLINE_YEARS = 10
    # Not C40.PA, a fund of the same house that follows the CAC 40 ESG, a filtered index.
    CAC40_FUND = "CAC.PA"
    # The drawing is taller than that of the other charts.
    MOST_STEPS = 7

    Index = Data.define(:name, :symbol, :result) do
      delegate :rows, to: :result

      def headline = rows.find { |row| row.years == HEADLINE_YEARS }

      def chart
        returns = rows.to_h { [it.years, [it.worst.yearly, it.best.yearly, it.median]] }
        Charts::Ranges.new(returns, most_steps: MOST_STEPS)
      end
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select(&:result)
    end

    def last_date = indexes.map { |index| index.result.last_month }.max&.end_of_month

    private

    def sp500
      result = Assets::HoldingPeriodsService.call(symbol: "^SP500TR", years: YEARS)
      Index.new(name: "S&P 500", symbol: "^GSPC", result: result)
    end

    def cac40
      result = Assets::HoldingPeriodsService.call(symbol: CAC40_FUND, years: YEARS, earlier: Cac40GrossReturn::CLOSES)
      Index.new(name: "CAC 40", symbol: "^FCHI", result: result)
    end
  end
end
