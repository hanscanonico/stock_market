# frozen_string_literal: true

module Articles
  # Missing the N best sessions divides total growth by those sessions' gross returns; cash is assumed to earn 0%.
  class MissedBestDaysService
    include Callable
    include ArticleDataQueries

    Row = Data.define(:missed, :annualized, :final_value)
    Result = Data.define(:as_of, :start_date, :series, :amount, :sessions, :rows)

    def initialize(symbol:, years:, missed: [5, 10, 20, 30], amount: 10_000)
      @symbol = symbol
      @years = years
      @missed = missed
      @amount = amount
    end

    def call
      asset = find_assets([@symbol]).first
      return unless asset

      cached("missed_best_days", [asset], @symbol, @years, @missed, @amount) { compute(asset) }
    end

    private

    def compute(asset)
      as_of = latest_close(asset)&.first
      return if as_of.nil?

      closes = closes_between(asset, as_of.years_ago(@years), as_of)
      return if closes.size < 2 || closes.first.first > as_of.years_ago(@years) + START_TOLERANCE_DAYS
      return if contiguous_segments(closes).size > 1

      Result.new(as_of: as_of, start_date: closes.first.first, series: series_for(asset), amount: @amount,
                 sessions: closes.size - 1, rows: rows(closes))
    end

    def rows(closes)
      gross = closes.each_cons(2).map { |(_, before), (_, after)| after / before }
      best = gross.max(@missed.max)
      growth = closes.last.last / closes.first.last

      [0, *@missed].map do |count|
        remaining = growth / best.first(count).reduce(1.0, :*)
        Row.new(missed: count, annualized: annualized_percent(remaining, closes.first.first, closes.last.first),
                final_value: @amount * remaining)
      end
    end
  end
end
