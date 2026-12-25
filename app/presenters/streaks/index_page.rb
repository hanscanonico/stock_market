# frozen_string_literal: true

module Streaks
  class IndexPage
    STUDY = "streaks"
    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :last_date, :units, to: :result

      # The periods that are over. The days have the session under way.
      def finished_units = units.except(:day).select { |_, unit| unit.current }

      # Nil after an unchanged close, until the next move. An unchanged price only ends a run with the session.
      def day_run(live)
        last = units.fetch(:day).current
        change = live.change_in_progress if last_date == live.asset.current_price_date
        return last if change.nil?
        return (last if live.moving?) if change.zero?

        today = { direction: change <=> 0, last_date: live.date, change: change }
        return Assets::StreaksService::Streak.new(length: 1, **today) unless last&.direction == today[:direction]

        last.with(length: last.length + 1, last_date: live.date,
                  change: ((100 + last.change) * (100 + change) / 100) - 100)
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

    def last_date = indexes.map(&:last_date).max

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC", from: Extremes::IndexPage::SP500_FROM)

    def index(name, symbol, from: nil)
      Index.new(name: name, symbol: symbol, result: Assets::StreaksService.call(symbol: symbol, from: from))
    end
  end
end
