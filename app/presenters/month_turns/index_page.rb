# frozen_string_literal: true

module MonthTurns
  class IndexPage
    STUDY = "month_turns"
    SP500_SINCE = Date.new(1950, 1, 1)

    Index = Data.define(:name, :symbol, :result) do
      delegate :last_date, :overall, :decades, to: :result

      def first_year = result.years.first.label
      def years = result.years.reverse
      def chart = Charts::Columns.new(decades.to_h { [it.label, [it.turns.average, it.others.average]] })
      # Counted per session: over a falling year, a few sessions lose less than many.
      def years_ahead = result.years.count { |year| year.turns.average > year.others.average }

      def so_far(live) = LiveQuotes::PeriodSoFar.of(result.under_way, live)

      # Its first session is no longer to come once it has a price.
      def next_turn(live)
        first_day = result.next_turn&.first_day
        result.next_turn if first_day && Date.current <= first_day && live.date < first_day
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

    def last_date = indexes.map { |index| index.result.as_of }.max

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC", from: SP500_SINCE)

    def index(name, symbol, from: nil)
      Index.new(name: name, symbol: symbol, result: Assets::MonthTurnsService.call(symbol: symbol, from: from))
    end
  end
end
