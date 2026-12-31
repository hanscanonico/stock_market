# frozen_string_literal: true

module Statistics
  # The main figure of each page about the history of an index, side by side.
  class IndexPage
    SOURCES = { streaks: Streaks::IndexPage, extremes: Extremes::IndexPage,
                bear_markets: BearMarkets::IndexPage, months: CalendarMonths::IndexPage,
                holding_periods: HoldingPeriods::IndexPage }.freeze

    # A source is nil until it has enough prices for the index.
    Index = Data.define(:name, :symbol, :volatility, *SOURCES.keys) do
      delegate :last_date, to: :streaks

      def longest_run(direction) = streaks.units.fetch(:day).public_send(direction).first
      def extreme(period, side) = (extremes.periods.fetch(period).public_send(side).first if extremes)
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    def indexes
      @indexes ||= pages[:streaks].indexes.map { |index| build_index(index.name, index.symbol, index.last_date) }
    end

    def last_date = indexes.map(&:last_date).max

    def standings(now) = Standings.new(locale: @locale, streaks: pages[:streaks]).at(now)

    private

    def pages = @pages ||= SOURCES.transform_values { |page| page.build(locale: @locale) }

    def build_index(name, symbol, date)
      details = pages.transform_values { |page| page.indexes.find { |index| index.symbol == symbol } }
      Index.new(name: name, symbol: symbol, volatility: volatility(symbol, date), **details)
    end

    def volatility(symbol, date)
      Assets::VolatilityService.call(assets: Asset.where(symbol: symbol), date: date).first&.volatility
    end
  end
end
