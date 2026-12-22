# frozen_string_literal: true

module Assets
  # The deepest fall within each year, from a high close to a later low, and the change of the year itself.
  class YearlyFallsService
    include Callable
    include ArticleDataQueries

    Year = Data.define(:fall, :from, :to, :change)
    Result = Data.define(:first_date, :last_date, :years)

    def initialize(symbol:, from: nil)
      @symbol = symbol
      @from = from
    end

    def call
      asset = find_assets([@symbol]).first
      cached("yearly_falls", [asset], @symbol, @from) { compute(asset) } if asset
    end

    private

    def compute(asset)
      closes = closes_since_last_hole(asset, from: @from)
      return if closes.size < 2

      Result.new(first_date: closes.first.first, last_date: closes.last.first, years: years(closes))
    end

    # A year starts from the last close of the year before, for its fall as for its change.
    def years(closes)
      closes.each_cons(2).group_by { |_, (date, _)| date.year }.transform_values do |moves|
        summarize([moves.first.first, *moves.map(&:last)])
      end
    end

    def summarize(closes)
      peak = closes.first
      falls = closes.map do |date, close|
        peak = [date, close] if close > peak.last
        [change_percent(peak.last, close), peak.first, date]
      end
      fall, from, to = falls.min_by(&:first)
      Year.new(fall: fall, from: from, to: to, change: change_percent(closes.first.last, closes.last.last))
    end
  end
end
