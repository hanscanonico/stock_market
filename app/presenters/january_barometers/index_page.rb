# frozen_string_literal: true

module JanuaryBarometers
  class IndexPage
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

      def january_so_far(live)
        month = result.under_way[:january]
        # Until February has a close, that of January is still the last one here.
        way = month&.first_day&.month == 1 ? :of : :month_of
        so_far = LiveQuotes::PeriodSoFar.public_send(way, month, live)
        so_far if so_far&.date&.month == 1
      end

      def answer? = [record(:january).up, record(:january).down].all? { |summary| summary.total.positive? }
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

    # The CAC 40's prices lack the first session of 1995 and of 2012, which moves the fifth one.
    def cac40 = index("CAC 40", "^FCHI", CAC40_SINCE, %i[january])
    def sp500 = index("S&P 500", "^GSPC", SP500_SINCE, %i[first_sessions january])

    def index(name, symbol, since, signs)
      result = Assets::JanuaryBarometerService.call(symbol: symbol, since: since)
      Index.new(name: name, symbol: symbol, signs: signs, result: result)
    end
  end
end
