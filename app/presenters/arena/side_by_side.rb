# frozen_string_literal: true

module Arena
  # Backtests over the days they all cover, each as if it had been worth one stake on the first of them.
  class SideBySide
    MOST = 5
    COLORS = [*LineChart::STRATEGY_COLORS.values, LineChart::WINNER_COLOR].freeze # one for each test
    MOST_POINTS = 1_500 # no screen has room for more

    Row = Data.define(:backtest, :points) { include MeasuredCurve } # without a +backtest+, the asset held

    # +tests+ have a result, and their series with it.
    def initialize(tests)
      @tests = tests
    end

    def shared? = first_day < last_day
    def starts_on = Date.iso8601(first_day)
    def ends_on = Date.iso8601(last_day)

    # The one that made the most first, the asset held in its place among them.
    def rows = @rows ||= [*tested, *held].sort_by { |row| -row.final_value }
    def tested = @tested ||= @tests.map { |test| Row.new(backtest: test, points: shared(test.equity)) }

    # What most of the tests are compared with, or the S&P 500 if it is a draw. Nil if none is.
    def held = @held ||= (Row.new(backtest: nil, points: shared(held_beside.benchmark)) if held_beside)
    def held_symbol = held_beside&.benchmark_symbol
    def held_name = Asset.named(held_symbol).common_name
    def held_label = I18n.t("arena.backtests.summary.benchmark", asset: held_name)

    def chart_data
      lines = tested.zip(names, COLORS).map { |row, name, color| LineChart.line(name, row.values, color: color) }
      lines << LineChart.held(held_label, held.values, asset: held_name) if held
      LineChart.thinned(LineChart.payload(days, lines), most: MOST_POINTS)
    end

    def chart_options = LineChart.options(LineChart::MONEY, y_axis: { type: "logarithmic" })

    private

    def held_beside
      return @held_beside if defined?(@held_beside)

      compared = @tests.select { |test| test.benchmark.any? }
      votes = compared.map(&:benchmark_symbol).tally
      symbol = votes.keys.max_by { |choice| [votes[choice], choice == Benchmark::SYMBOL ? 1 : 0, choice] }
      @held_beside = compared.find { |test| test.benchmark_symbol == symbol }
    end

    # As ISO 8601 text, which sorts like the days.
    def first_day = @first_day ||= @tests.map { |test| test.equity.first.first }.max
    def last_day = @last_day ||= @tests.map { |test| test.equity.last.first }.min

    def days
      @days ||= @tests.flat_map { |test| test.equity.map(&:first) }.grep(first_day..last_day).uniq.sort
    end

    # An assistant compares tests without a name too. Two that would say the same of themselves get their number.
    def names
      given = @tests.map do |test|
        test.name || (test.recipe ? ApplicationController.helpers.arena_recipe_label(test.recipe) : test.strategy_label)
      end
      given.each.with_index(1).map { |name, place| given.count(name) > 1 ? "#{name} (#{place})" : name }
    end

    # One that begins with those days keeps what its first purchases cost, an older one counts from its worth by then.
    # A day without a price keeps the value before it: crypto trades on Sundays, stocks don't.
    def shared(points)
      known = points.to_h
      value = points.take_while { |day, _value| day <= first_day }.last.last
      growth = points.first.first == first_day ? 1 : Backtest::STAKE.to_f / value
      days.map { |day| [day, ((value = known.fetch(day, value)) * growth).round(2)] }
    end
  end
end
