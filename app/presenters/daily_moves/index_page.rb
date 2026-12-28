# frozen_string_literal: true

module DailyMoves
  class IndexPage
    STUDY = "daily_moves"
    DRAWN_SIZE = 2

    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :last_date, :sessions, :sizes, :years, to: :result

      def recent_years = years.sort.reverse

      def chart
        counts = years.sort.to_h.transform_values { |sizes| sizes.fetch(DRAWN_SIZE) }
        Charts::Counts.new(counts.transform_values { [it.rises, it.falls] })
      end

      def this_year(size) = years.fetch(last_date.year).fetch(size).total
      def usual(size) = (full_years(size).values.sum.fdiv(full_years(size).size) if full_years(size).any?)
      def most(size) = full_years(size).max_by { |year, count| [count, year] }
      def fewest(size) = full_years(size).min_by { |year, count| [count, -year] }

      # With the day in progress, if it ends at its current price: its size and the year's days of that size.
      def day_now(live)
        change = live.change_in_progress&.abs
        size = Assets::DailyMovesService::YEARLY_SIZES.rfind { |least| change >= least } if change
        [size, (years.dig(live.date.year, size)&.total || 0) + 1] if size
      end

      private

      # The history starts during its first year, and the last one isn't over.
      def full_years(size)
        years.except(first_date.year, last_date.year).transform_values { |sizes| sizes.fetch(size).total }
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

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC", from: Extremes::IndexPage::SP500_FROM)

    def index(name, symbol, from: nil)
      Index.new(name: name, symbol: symbol, result: Assets::DailyMovesService.call(symbol: symbol, from: from))
    end
  end
end
