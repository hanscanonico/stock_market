# frozen_string_literal: true

module Arena
  # How a finished round went, day by day: its winner, its best Claude agent and the Random Monkey against the
  # S&P 500. An agent that joined late is left out, because its return starts from another day.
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
      @winner = round.winner
      whole = round.entries.reject { |entry| round.joined_late?(entry) }
      @claude = whole.find { |entry| StrategyRegistry.claude_keys.include?(entry.agent.strategy_key) }
      monkey = whole.find { |entry| entry.agent.strategy_key == "random_monkey" }
      @entries = [@winner, @claude, monkey].compact.uniq
      @values = Snapshot.where(arena_round_id: @entries.map(&:id)).order(:date)
                        .pluck(:arena_round_id, :date, :total_value).group_by(&:first)
                        .transform_values { |rows| rows.to_h { |_, date, value| [date, value] } }
    end

    def drawable? = @values.each_value.flat_map(&:keys).uniq.size >= MIN_DAYS

    # The Claude agents joined the Arena months after the others.
    def claude? = @claude.present?

    def data
      LineChart.payload(@dates, [*@entries.map { |entry| line(entry) }, benchmark_line].compact)
    end

    def options = LineChart.options(LineChart::PERCENT)

    private

    def line(entry)
      points = growth(@values.fetch(entry.id, {}), entry.starting_cash)
      agent = entry.agent
      return LineChart.winner(agent, points) if entry == @winner

      LineChart.line(agent.name, points, color: LineChart.color_for(agent.strategy_key))
    end

    def benchmark_line
      series = Benchmark.live_series(@dates).to_h
      LineChart.benchmark(I18n.t("arena.benchmark.name"), growth(series, series.values.first)) if series.any?
    end

    def growth(values, stake)
      @dates.map { |date| values[date] && ((values[date] / stake) - 1).to_f.round(4) }
    end
  end
end
