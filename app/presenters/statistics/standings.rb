# frozen_string_literal: true

module Statistics
  # The indexes side by side, each at its current price or at its last close without one.
  class Standings
    Standing = Data.define(:index, :this_year, :level) do
      delegate :name, :symbol, to: :index
      delegate :record, :from_record, to: :level

      def last_date = level.live.date
      def current_run = index.day_run(level.live)
      def year = this_year&.so_far(level.live)
    end

    def initialize(locale: I18n.locale, streaks: Streaks::IndexPage.build(locale: locale))
      @indexes = streaks.indexes
      @years = YearlyFalls::IndexPage.build(locale: locale).indexes.index_by(&:symbol)
    end

    def symbols = @indexes.map(&:symbol)

    def at(now)
      @indexes.filter_map do |index|
        level = now.level_of(index.symbol)
        Standing.new(index: index, this_year: @years[index.symbol], level: level) if level
      end
    end
  end
end
