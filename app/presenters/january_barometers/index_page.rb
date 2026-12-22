# frozen_string_literal: true

module JanuaryBarometers
  class IndexPage
    # New York traded on Saturdays until 1952, and our prices lack those sessions.
    SP500_SINCE = 1953
    CAC40_SINCE = 1991
    # The last day of January each sign can end on.
    SIGN_ENDS = { first_sessions: Assets::JanuaryBarometerService::FIRST_SESSIONS_END, january: 31 }.freeze

    Index = Data.define(:name, :symbol, :signs, :result) do
      delegate :last_date, to: :result

      def years = result.years.reverse
      def latest = result.years.last
      def record(sign) = result.public_send(sign)
      def known_signs = signs.select { |sign| latest.public_send(sign) }

      # A sign still missing after its last possible day lacks prices: it will never come.
      def pending_sign = (signs - known_signs).find { |sign| last_date <= Date.new(latest.year, 1, SIGN_ENDS[sign]) }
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
