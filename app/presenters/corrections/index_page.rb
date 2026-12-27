# frozen_string_literal: true

module Corrections
  class IndexPage
    STUDY = "corrections"
    THRESHOLD = -10
    BEAR_MARKET = -20
    # The CAC 40's first close here, and a date when the S&P 500 wasn't in a fall of 10%.
    CAC40_SINCE = Date.new(1990, 3, 1)
    SP500_SINCE = Date.new(1950, 1, 1)

    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :last_date, :usual_rise_share, to: :result

      def corrections = result.corrections.reverse
      def standing(live) = Falls::Standing.new(result, live, entry: Assets::CorrectionsService::ENTRY)
      def chart = Charts::BelowHigh.new(result.lowest_months, threshold: THRESHOLD)
      def finished = result.corrections.select(&:over)
      def bear_markets = finished.select { |fall| fall.depth <= BEAR_MARKET }
      def shorter_falls = finished - bear_markets
      def days_between = (last_date - first_date).to_f / corrections.size
      def years_after = result.corrections.filter_map(&:year_after)

      # A fall not back at its high counts as the longest. Nil until half of the falls are back at theirs.
      def median_days(falls)
        days = falls.map(&:days_to_high)
        middle = days.compact.sort.values_at((days.size - 1) / 2, days.size / 2) if days.any?
        middle.sum / 2.0 if middle&.all?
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

    def last_date = indexes.map(&:last_date).max

    private

    def cac40 = index("CAC 40", "^FCHI", CAC40_SINCE)
    def sp500 = index("S&P 500", "^GSPC", SP500_SINCE)

    def index(name, symbol, since)
      Index.new(name: name, symbol: symbol, result: Assets::CorrectionsService.call(symbol: symbol, since: since))
    end
  end
end
