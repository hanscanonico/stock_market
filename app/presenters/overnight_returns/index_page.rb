# frozen_string_literal: true

module OvernightReturns
  class IndexPage
    # Before 2002, the index's opens don't agree with those of its shares.
    CAC40_FROM = Date.new(2001, 12, 28)

    ORDER_COST_PERCENT = 0.01
    STAKE = 100

    Market = Data.define(:name, :symbol, :currency, :result) do
      delegate :first_date, :last_date, :days, :total, :rising_nights, :rising_sessions, to: :result

      def this_year = result.years.fetch(last_date.year)
      # The history starts during its first year.
      def recent_years = result.years.except(first_date.year).sort.reverse
      def full_years = recent_years.to_h.except(last_date.year).values
      def night_years = full_years.count(&:night_ahead?)

      # What STAKE became overnight, in session and all the time.
      def chart
        Charts::Growth.new(result.months.map do |date, grown|
          [date, [grown.night, grown.session, grown.whole].map { it * STAKE }]
        end)
      end

      def session_after_costs = total.session * ((1 - (ORDER_COST_PERCENT / 100))**(days * 2))
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def markets
      @markets ||= (@locale == :fr ? [cac40, sp500, nasdaq100] : [sp500, nasdaq100, cac40]).select(&:result)
    end

    def last_date = markets.map(&:last_date).max

    private

    def sp500 = market("S&P 500 (SPY)", "SPY", "USD")
    def nasdaq100 = market("Nasdaq 100 (QQQ)", "QQQ", "USD")
    def cac40 = market("CAC 40", "^FCHI", "EUR", from: CAC40_FROM)

    def market(name, symbol, currency, from: nil)
      Market.new(name: name, symbol: symbol, currency: currency,
                 result: Assets::OvernightReturnsService.call(symbol: symbol, from: from))
    end
  end
end
