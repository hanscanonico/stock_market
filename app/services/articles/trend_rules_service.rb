# frozen_string_literal: true

module Articles
  # What rules on moving averages earned before and after a given year, against holding the index.
  # A rule decides at one close and trades at the next. Out of the index, it earns the short-term rate.
  class TrendRulesService
    include Callable
    include ArticleDataQueries

    PRICE = 1
    RULES = [*(20..300).step(20).map { |slow| [PRICE, slow] },
             *[10, 20, 50, 100].product([50, 100, 150, 200, 250]).select { |fast, slow| fast < slow }].freeze
    # Every rule starts on the same day, once the longest average exists.
    WARMUP = 300
    FEE = 0.001

    Row = Data.define(:fast, :slow, :before, :after, :fall) do
      def on_price? = fast == PRICE
    end
    Split = Data.define(:year, :hold, :rows) do
      def best_before(count) = rows.max_by(count, &:before)
      def winners(side) = rows.count { |row| row.public_send(side) > hold.public_send(side) }
    end
    Result = Data.define(:as_of, :start_date, :series, :splits) do
      def split(year) = splits.find { |split| split.year == year }
    end

    def initialize(symbol:, cash:, years:)
      @symbols = [symbol, cash]
      @years = years
    end

    def call
      index, cash = find_assets(@symbols)
      cached("trend_rules", [index, cash], *@symbols, @years) { compute(index, cash) } if cash
    end

    private

    def compute(index, cash)
      bars = closes_since_last_hole(index)
      return if bars.size <= WARMUP + 1

      @dates, @closes = bars.transpose
      @sums = @closes.each_with_object([0.0]) { |close, sums| sums << (sums.last + close) }
      @interest = interest(closes_between(cash, nil, @dates.last).to_h)
      Result.new(as_of: @dates.last, start_date: @dates[WARMUP], series: series_for(index), splits: splits)
    end

    # What cash grows by from each session to the next, at the last rate known.
    def interest(rates)
      rate = 0.0
      @dates.each_cons(2).map do |date, following|
        rate = rates.fetch(date, rate)
        1 + (rate / 100 * (following - date).to_i / 365)
      end
    end

    def splits
      hold = @closes.drop(WARMUP)
      curves = RULES.index_with { |fast, slow| curve(fast, slow) }
      @years.filter_map do |year|
        at = @dates.drop(WARMUP).rindex { |date| date.year < year }
        next if at.nil? || at.zero? || at == hold.size - 1

        rows = curves.map { |rule, values| row(rule, values, at) }
        Split.new(year: year, hold: row([nil, nil], hold, at), rows: rows)
      end
    end

    def curve(fast, slow)
      held = false
      value = 1.0
      ((WARMUP + 1)...@closes.size).each_with_object([value]) do |session, values|
        wanted = average(session - 2, fast) > average(session - 2, slow)
        value *= 1 - FEE if wanted != held
        held = wanted
        value *= held ? @closes[session] / @closes[session - 1] : @interest[session - 1]
        values << value
      end
    end

    def average(session, length) = (@sums[session + 1] - @sums[session + 1 - length]) / length

    def row((fast, slow), values, at)
      Row.new(fast: fast, slow: slow, before: annualized(values, 0, at), after: annualized(values, at, values.size - 1),
              fall: deepest_fall(values))
    end

    def annualized(values, from, to)
      annualized_percent(values[to] / values[from], @dates[WARMUP + from], @dates[WARMUP + to])
    end

    def deepest_fall(values)
      peak = values.first
      values.map { |value| (value / (peak = [peak, value].max)) - 1 }.min * 100
    end
  end
end
