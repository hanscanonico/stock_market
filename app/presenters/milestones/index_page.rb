# frozen_string_literal: true

module Milestones
  class IndexPage
    STUDY = "milestones"
    Row = Data.define(:level, :reached_on, :days, :last_below_on)

    Market = Data.define(:name, :symbol, :currency, :step, :result) do
      delegate :last_date, :milestones, to: :result

      # Highest first, each with the days since the level before.
      def rows
        [nil, *milestones].each_cons(2).map do |before, milestone|
          Row.new(**milestone.to_h, days: ((milestone.reached_on - before.reached_on).to_i if before))
        end.reverse
      end

      def spans = (Spans.new(milestones, last_date: last_date) if milestones.map(&:reached_on).uniq.many?)

      # Above every close, that of the day before the price included: a coin's is stored ten hours late.
      def next_level(live)
        day_before = live.key_figures.previous_close.to_f if live.quoted?
        (([milestones.last.level, day_before].compact.max / step).floor + 1) * step
      end

      # In %, negative once the price is above the next level.
      def gap(live) = ((next_level(live) / live.price.to_f) - 1) * 100
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, *others] : [*others, cac40]).select(&:result)
    end

    def last_date = indexes.map(&:last_date).max

    private

    def cac40 = market("CAC 40", "^FCHI", from: 3_000, step: 1_000)

    def others
      [market("S&P 500", "^GSPC", from: 1_000, step: 1_000), market("Nasdaq 100", "^NDX", from: 5_000, step: 5_000),
       market("Bitcoin", "BTC-USD", from: 10_000, step: 10_000, currency: "USD")]
    end

    def market(name, symbol, from:, step:, currency: nil)
      Market.new(name: name, symbol: symbol, currency: currency, step: step,
                 result: Assets::MilestonesService.call(symbol: symbol, from: from, step: step))
    end
  end
end
