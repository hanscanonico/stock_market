# frozen_string_literal: true

module LatestSessions
  class IndexPage
    Market = Data.define(:name, :symbol, :currency, :result) do
      delegate :first_date, :sessions, :run, :record_on, :record_close, to: :result

      delegate :date, to: :last, prefix: true

      def last = sessions.first
      def at_record? = record_on == last_date
      def equals_record? = last.close == record_close
      def below_record = ((last.close / record_close) - 1) * 100
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def markets
      @markets ||= (@locale == :fr ? [cac40, *others] : [*others, cac40]).select(&:result)
    end

    def last_date = markets.map(&:last_date).max

    private

    def cac40 = market("CAC 40", "^FCHI")

    def others
      [market("S&P 500", "^GSPC", from: Extremes::IndexPage::SP500_FROM), market("Nasdaq 100", "^NDX"),
       market("Bitcoin", "BTC-USD", currency: "USD")]
    end

    def market(name, symbol, from: nil, currency: nil)
      Market.new(name: name, symbol: symbol, currency: currency,
                 result: Assets::LatestSessionsService.call(symbol: symbol, from: from))
    end
  end
end
