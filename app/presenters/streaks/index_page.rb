# frozen_string_literal: true

module Streaks
  class IndexPage
    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :last_date, :units, to: :result

      def current_units = units.select { |_, unit| unit.current }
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
      Index.new(name: name, symbol: symbol, result: Assets::StreaksService.call(symbol: symbol, from: from))
    end
  end
end
