# frozen_string_literal: true

module Assets
  # The ten worst and ten best sessions of a stock, each with its market that day and the stock over the month after.
  class RecordDaysService
    include Callable
    include ArticleDataQueries

    SESSIONS_AFTER = 21

    Day = Data.define(:date, :change, :market_change, :change_after)
    Result = Data.define(:first_date, :last_date, :past_year, :worst, :best)

    def initialize(symbol:, market:, from: nil)
      @symbol = symbol
      @market = market
      @from = from
    end

    def call
      assets = find_assets([@symbol, @market])
      cached("record_days", assets, @symbol, @market, @from) { compute(*assets) } if assets.size == 2
    end

    private

    def compute(stock, market)
      found = ExtremesService.call(symbol: stock.symbol, from: @from)
      return unless found

      @bars = closes_between(stock, found.first_date, found.last_date)
      @positions = @bars.each_with_index.to_h { |(date, _), position| [date, position] }
      @market_changes = daily_changes(market, found)
      days = found.periods.fetch(:day)
      Result.new(first_date: found.first_date, last_date: found.last_date, past_year: found.past_year,
                 worst: days.worst.map { |move| day(move) }, best: days.best.map { |move| day(move) })
    end

    def daily_changes(asset, found)
      closes_between(asset, found.first_date, found.last_date).each_cons(2).to_h do |(_, before), (date, close)|
        [date, change(before, close)]
      end
    end

    def day(move)
      Day.new(date: move.date, change: move.change, market_change: @market_changes[move.date],
              change_after: change_after(@positions.fetch(move.date)))
    end

    def change_after(position)
      later = @bars[position + SESSIONS_AFTER]
      change(@bars[position].last, later.last) if later
    end

    def change(first, last) = PriceChange.new(first_price: first, last_price: last).percent_change
  end
end
