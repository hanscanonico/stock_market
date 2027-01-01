# frozen_string_literal: true

module Arena
  # How a finished round went, day by day: its winner, its best Claude agent and the Random Monkey against the
  # S&P 500 and the band of 1,000 monkeys. An agent that joined late is left out, as its return starts from another day.
  class RoundChart
    MIN_DAYS = 5

    # Nil without the winner, or over days that would not end on the returns of the standings.
    def self.build(round)
      return if round.closed_late? || round.joined_late?(round.winner)

      chart = new(round)
      chart if chart.drawable?
    end

    def initialize(round)
      @dates = (round.started_on..round.closed_on).to_a
      @round = round
      whole = round.entries.reject { |entry| round.joined_late?(entry) }
      @claude = whole.find { |entry| StrategyRegistry.claude_keys.include?(entry.agent.strategy_key) }
      monkey = whole.find { |entry| entry.agent.strategy_key == "random_monkey" }
      @entries = [round.winner, @claude, monkey].compact.uniq
      @values = Snapshot.where(arena_round_id: @entries.map(&:id)).order(:date)
                        .pluck(:arena_round_id, :date, :total_value).group_by(&:first)
                        .transform_values { |rows| rows.to_h { |_, date, value| [date, value] } }
      @band = MonkeyBand.of(round)
    end

    def drawable? = @values.each_value.flat_map(&:keys).uniq.size >= MIN_DAYS

    # The Claude agents joined the Arena months after the others.
    def claude? = @claude.present?

    def monkeys? = @band.present?

    def data
      LineChart.payload(@dates, [*@entries.map { |entry| line(entry) }, benchmark_line, *monkey_lines].compact)
    end

    def options = LineChart.options(Charts::NumberFormat::CHANGE)

    private

    def line(entry)
      points = growth(@values.fetch(entry.id, {}), entry.starting_cash)
      agent = entry.agent
      drawn = if entry == @round.winner
                LineChart.winner(agent, points)
              else
                LineChart.line(agent.name, points, color: LineChart.color_for(agent.strategy_key))
              end
      LineChart.across(@round.outage, @dates, drawn)
    end

    def benchmark_line
      series = Benchmark.live_series(@dates).to_h
      LineChart.market(growth(series, series.values.first)) if series.any?
    end

    def monkey_lines
      return [] unless monkeys?

      low, median, high = @band.series(@dates)
      LineChart.band(low:, median:, high:)
    end

    def growth(values, stake) = PriceChange.series(values.values_at(*@dates), from: stake)
  end
end
