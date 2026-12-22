# frozen_string_literal: true

module Assets
  # Counts the sessions that closed at least so many percent away from the close before.
  class DailyMovesService
    include Callable
    include ArticleDataQueries

    SIZES = [1, 2, 3, 4, 5].freeze
    YEARLY_SIZES = [1, 2, 3].freeze

    Count = Data.define(:rises, :falls) do
      def total = rises + falls
    end
    Result = Data.define(:first_date, :last_date, :sessions, :sizes, :years)

    def initialize(symbol:, from: nil)
      @symbol = symbol
      @from = from
    end

    def call
      asset = find_assets([@symbol]).first
      cached("daily_moves", [asset], @symbol, @from) { compute(asset) } if asset
    end

    private

    def compute(asset)
      closes = closes_since_last_hole(asset, from: @from)
      return if closes.size < 2

      moves = closes.each_cons(2).map { |(_, before), (date, close)| [date, percent(before, close)] }
      Result.new(first_date: closes.first.first, last_date: closes.last.first, sessions: moves.size,
                 sizes: count(moves, SIZES), years: yearly(moves))
    end

    # Rounded far below what a close can show, so that an exact 1% isn't lost to binary fractions.
    def percent(before, close) = (((close / before) - 1) * 100).round(9)

    def yearly(moves) = moves.group_by { |date, _| date.year }.transform_values { |year| count(year, YEARLY_SIZES) }

    def count(moves, sizes)
      sizes.index_with do |size|
        Count.new(rises: moves.count { |_, change| change >= size }, falls: moves.count { |_, change| change <= -size })
      end
    end
  end
end
