# frozen_string_literal: true

module AverageCrosses
  class IndexPage
    STUDY = "averages"

    # From a death cross to the next golden cross. The history can start with a golden cross and end on a death cross.
    Spell = Data.define(:death, :golden) do
      def change = finished? ? ((golden.close / death.close) - 1) * 100 : nil
      def finished? = death.present? && golden.present?
    end

    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :as_of, :gap, :last_cross, :outcomes, to: :result

      # Newest first.
      def spells
        result.crosses.slice_before { |cross| !cross.golden }.map do |crosses|
          golden, death = crosses.partition(&:golden).map(&:first)
          Spell.new(death: death, golden: golden)
        end.reverse
      end

      def finished = spells.select(&:finished?)
      def deepest = finished.min_by(&:change)

      # The cross that a day in progress makes if it ends at its current price.
      def cross_now(live)
        return unless live&.day_in_progress

        golden = result.gap_at(live.price.to_f).positive?
        (golden ? :golden : :death) if golden != result.gap.positive?
      end

      def count(golden:) = result.crosses.count { |cross| cross.golden == golden }
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500, nasdaq100] : [sp500, nasdaq100, cac40]).select(&:result)
    end

    def last_date = indexes.map(&:as_of).max

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC")
    def nasdaq100 = index("Nasdaq 100", "^NDX")

    def index(name, symbol)
      Index.new(name: name, symbol: symbol, result: Articles::AverageCrossesService.call(symbol: symbol))
    end
  end
end
