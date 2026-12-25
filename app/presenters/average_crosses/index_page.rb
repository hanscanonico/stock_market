# frozen_string_literal: true

module AverageCrosses
  class IndexPage
    STUDY = "averages"
    # The settings of an indicator alert on each cross.
    ALERTS = { golden: "crosses_above", death: "crosses_below" }.transform_values do |comparator|
      { indicator_kind: "sma", period: Articles::AverageCrossesService::FAST, output: "value", comparator: comparator,
        compare_kind: "sma", compare_period: Articles::AverageCrossesService::SLOW, compare_output: "value" }
    end.freeze

    # From a death cross to the next golden cross. The history can start with a golden cross and end on a death cross.
    Spell = Data.define(:death, :golden) do
      def change = finished? ? ((golden.close / death.close) - 1) * 100 : nil
      def finished? = death.present? && golden.present?
    end

    # How far the 50-day average stands from the 200-day one, in %, at the current price or at a close.
    Gap = Data.define(:size, :date, :moving) do
      alias_method :moving?, :moving
    end

    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :as_of, :last_cross, :outcomes, to: :result

      # Newest first.
      def spells
        result.crosses.slice_before { |cross| !cross.golden }.map do |crosses|
          golden, death = crosses.partition(&:golden).map(&:first)
          Spell.new(death: death, golden: golden)
        end.reverse
      end

      def finished = spells.select(&:finished?)
      def deepest = finished.min_by(&:change)

      def gap_now(live)
        return Gap.new(size: result.gap, date: as_of, moving: false) unless live.day_in_progress

        Gap.new(size: result.gap_at(live.price.to_f), date: live.date, moving: live.moving?)
      end

      # The cross that a day in progress makes if it ends at its current price.
      def cross_now(gap)
        golden = gap.size.positive?
        (golden ? :golden : :death) if golden != result.gap.positive?
      end

      # The one that the next closes can make.
      def next_cross(gap)
        last_size = gap.moving? ? result.gap : gap.size
        last_size.positive? ? :death : :golden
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
