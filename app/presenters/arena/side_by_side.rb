# frozen_string_literal: true

module Arena
  # Backtests over the days they all cover, each as if it had been worth one stake on the first of them.
  class SideBySide
    MOST = 5
    COLORS = [*LineChart::STRATEGY_COLORS.values, LineChart::WINNER_COLOR].freeze # one for each test
    MOST_POINTS = 1_500 # no screen has room for more

    # Without a +backtest+, the asset held.
    Row = Data.define(:backtest, :points) do
      def value = points.last.last
      def return_pct = Backtest.return_pct(value)
      def annual_return_pct = EquityCurve.annual_return_pct(points)
      def max_drawdown = EquityCurve.max_drawdown_pct(points)
    end

    # +tests+ have a result, and their series with it.
    def initialize(tests)
      @tests = tests
    end

    def shared? = first_day < last_day
    def starts_on = Date.iso8601(first_day)
    def ends_on = Date.iso8601(last_day)

    # The one that made the most first, the asset held in its place among them.
    def rows = @rows ||= [*tested, *held].sort_by { |row| -row.value }
    def tested = @tested ||= @tests.map { |test| Row.new(backtest: test, points: shared(test.equity)) }

    # What most of the tests are compared with, or the S&P 500 if it is a draw.
    def held_symbol
      @held_symbol ||= compared.map(&:benchmark_symbol).tally
                               .max_by { |symbol, count| [count, symbol == Benchmark::SYMBOL ? 1 : 0] }&.first
    end

    def held
      test = compared.find { |candidate| candidate.benchmark_symbol == held_symbol } or return
      @held ||= Row.new(backtest: nil, points: shared(test.benchmark))
    end

    def held_label = I18n.t("arena.backtests.summary.benchmark", symbol: held_symbol)

    def chart_data
      lines = tested.zip(COLORS).map { |row, color| LineChart.line(row.backtest.name, drawn(row), color: color) }
      lines << LineChart.held(held_label, drawn(held), symbol: held_symbol) if held
      LineChart.payload(days.values_at(*drawn_places), lines)
    end

    def chart_options = LineChart.options(LineChart::MONEY, y_axis: { type: "logarithmic" })

    private

    def compared = @compared ||= @tests.select { |test| test.benchmark.any? }

    # As ISO 8601 text, which sorts like the days.
    def first_day = @first_day ||= @tests.map { |test| test.equity.first.first }.max
    def last_day = @last_day ||= @tests.map { |test| test.equity.last.first }.min

    def days
      @days ||= @tests.flat_map { |test| test.equity.map(&:first) }.grep(first_day..last_day).uniq.sort
    end

    # One that begins with those days keeps what its first purchases cost, an older one counts from its worth by then.
    # A day without a price keeps the value before it: crypto trades on Sundays, stocks don't.
    def shared(points)
      known = points.to_h
      value = points.take_while { |day, _value| day <= first_day }.last.last
      growth = points.first.first == first_day ? 1 : Backtest::STAKE.to_f / value
      days.map { |day| [day, ((value = known.fetch(day, value)) * growth).round(2)] }
    end

    def drawn(row) = row.points.map(&:last).values_at(*drawn_places)

    def drawn_places
      @drawn_places ||= 0.step(days.size - 1, days.size.fdiv(MOST_POINTS).ceil).to_a | [days.size - 1]
    end
  end
end
