# frozen_string_literal: true

module YearlyFalls
  class IndexPage
    STUDY = "yearly_falls"
    CORRECTION = 10

    Index = Data.define(:name, :symbol, :result) do
      delegate :last_date, to: :result

      def this_year = result.years.fetch(last_date.year)

      def so_far(live)
        LiveQuotes::IndexYear.new(symbol: symbol, year: last_date.year, change: this_year.change, last_date: last_date)
                             .newest(live)
      end

      # The history starts during its first year.
      def recent_years = result.years.except(result.first_date.year).sort.reverse
      def full_years = recent_years.to_h.except(last_date.year)
      # The oldest first.
      def drawn_years = recent_years.reverse
      def chart = Charts::Columns.new(drawn_years.map { |_, year| [year.change, year.fall] })
      def corrections = full_years.values.select { |year| year.fall <= -CORRECTION }
      def corrections_ended_higher = corrections.count { |year| year.change.positive? }
      def average_fall = falls.sum / falls.size
      def median_fall = Median.of(falls)
      def calmest = full_years.max_by { |_, year| year.fall }
      def hardest = full_years.min_by { |_, year| year.fall }

      private

      def falls = full_years.values.map(&:fall)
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

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC", from: Extremes::IndexPage::SP500_FROM)

    def index(name, symbol, from: nil)
      Index.new(name: name, symbol: symbol, result: Assets::YearlyFallsService.call(symbol: symbol, from: from))
    end
  end
end
