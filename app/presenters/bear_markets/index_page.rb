# frozen_string_literal: true

module BearMarkets
  class IndexPage
    STUDY = "bear_markets"
    HEADLINE_MONTHS = 12
    THRESHOLD = -20
    # The first close we hold for each index.
    CAC40_SINCE = Date.new(1990, 3, 1)
    SP500_SINCE = Date.new(1927, 12, 30)

    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :last_date, :horizons, to: :result

      def headline = horizons.fetch(HEADLINE_MONTHS)
      def bear_markets = result.bear_markets.reverse
      def standing(live) = Falls::Standing.new(result, live, entry: Assets::BearMarketsService::ENTRY)
      def chart = Charts::BelowHigh.new(result.lowest_months, threshold: THRESHOLD)
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select(&:result)
    end

    def months = Assets::BearMarketsService::MONTHS_AFTER
    def last_date = indexes.map(&:last_date).max

    private

    def cac40 = index("CAC 40", "^FCHI", CAC40_SINCE)
    def sp500 = index("S&P 500", "^GSPC", SP500_SINCE)

    def index(name, symbol, since)
      Index.new(name: name, symbol: symbol, result: Assets::BearMarketsService.call(symbol: symbol, since: since))
    end
  end
end
