# frozen_string_literal: true

module MonthTurns
  class IndexPage
    SP500_SINCE = Date.new(1950, 1, 1)

    Market = Data.define(:name, :result) do
      delegate :last_date, :overall, :decades, to: :result

      def first_year = result.years.first.label
      def years = result.years.reverse
      # Counted per session: over a falling year, a few sessions lose less than many.
      def years_ahead = result.years.count { |year| year.turns.average > year.others.average }
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def markets
      @markets ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select(&:result)
    end

    def last_date = markets.map(&:last_date).max

    private

    def cac40 = market("CAC 40", "^FCHI")
    def sp500 = market("S&P 500", "^GSPC", from: SP500_SINCE)

    def market(name, symbol, from: nil)
      Market.new(name: name, result: Assets::MonthTurnsService.call(symbol: symbol, from: from))
    end
  end
end
