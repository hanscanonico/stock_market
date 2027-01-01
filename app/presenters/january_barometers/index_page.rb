# frozen_string_literal: true

module JanuaryBarometers
  class IndexPage
    include BothIndexes

    STUDY = "january_barometers"
    # New York traded on Saturdays until 1952, and our prices lack those sessions.
    SP500_SINCE = 1953
    CAC40_SINCE = 1991

    Index = Data.define(:name, :symbol, :signs, :result) do
      delegate :last_date, to: :result

      def years = result.years.reverse
      def latest = result.years.last
      def record(sign) = result.public_send(sign)
      def known_signs = signs.select { |sign| latest.public_send(sign) }

      def first_sessions_so_far(live)
        LiveQuotes::PeriodSoFar.of(result.under_way[:first_sessions], live) if signs.include?(:first_sessions)
      end

      def january_so_far(live) = LiveQuotes::PeriodSoFar.january_of(result.under_way[:january], live)

      # {year => [change from February on, change in January]}, best January first.
      def chart
        full = result.years.select { it.january&.rest }.sort_by { -it.january.change }
        Charts::Columns.new(full.to_h { [it.year, [it.january.rest, it.january.change]] }) if full.many?
      end

      def answer? = [record(:january).up, record(:january).down].all? { |summary| summary.total.positive? }
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    def last_date = indexes.map(&:last_date).max
    def famous_patterns = FamousPatterns::IndexPage.outcomes_on("january_barometers")

    private

    # The CAC 40's prices lack the first session of 1995 and of 2012, which moves the fifth one.
    def cac40 = index("CAC 40", "^FCHI", CAC40_SINCE, %i[january])
    def sp500 = index("S&P 500", "^GSPC", SP500_SINCE, %i[first_sessions january])

    def index(name, symbol, since, signs)
      result = Assets::JanuaryBarometerService.call(symbol: symbol, since: since)
      Index.new(name: name, symbol: symbol, signs: signs, result: result)
    end
  end
end
