# frozen_string_literal: true

module Arena
  # Chart.js payloads for the Arena's line charts. A colour belongs to an entity, whatever its rank;
  # the set is checked for colour-blind separation on --paper-soft.
  module LineChart
    BENCHMARK_COLOR = Charts::OptionsBuilderService::INK_MUTED
    EVEN_SPLIT_COLOR = "#C27A12"
    AGENT_COLOR = Charts::OptionsBuilderService::EMERALD
    WINNER_COLOR = "#0A0A0A" # --ink: no other hue stays apart from all of the set
    STRATEGY_COLORS = {
      "claude_opus" => "#0F7A4D", "claude_sonnet" => "#3572C6", "claude_haiku" => "#C27A12",
      "random_monkey" => "#9A4FA8"
    }.freeze
    MONEY = Charts::NumberFormat.money("USD", decimals: 0..0).freeze

    module_function

    def color_for(strategy_key)
      STRATEGY_COLORS.fetch(strategy_key, AGENT_COLOR)
    end

    # The axis gives each day the same width, so days without a value have to keep their place.
    def every_day(dates) = (dates.min..dates.max).to_a

    # The dates may be ISO 8601 text, as a stored test has them.
    def payload(dates, lines)
      { labels: dates.map(&:to_s), datasets: lines }
    end

    # Where there is no room for more than +most+ days: every nth and the last, each with the newest value since the
    # one before, as an equal split may be priced once a week.
    def thinned(payload, most:)
      days = payload[:labels].size
      kept = 0.step(days - 1, days.fdiv(most).ceil).to_a | [days - 1]
      spans = kept.zip([-1, *kept]).map { |day, before| (before + 1)..day }
      lines = payload[:datasets].map { |line| line.merge(data: spans.map { |span| line[:data][span].compact.last }) }
      { labels: payload[:labels].values_at(*kept), datasets: lines }
    end

    # The label is for the tooltip, the name for the end of the line: chart_line_names.js cuts a long one.
    def line(label, points, color: AGENT_COLOR, name: label)
      { label: label, name: name, data: points, borderColor: color, spanGaps: true }
    end

    def winner(agent, points)
      line(agent.name, points, color: STRATEGY_COLORS.fetch(agent.strategy_key, WINNER_COLOR)).merge(borderWidth: 3)
    end

    def benchmark(label, points, name:)
      line(label, points, color: BENCHMARK_COLOR, name: name).merge(Charts::OptionsBuilderService::REFERENCE_LINE)
    end

    def market(points)
      benchmark(I18n.t("arena.benchmark.name"), points, name: I18n.t("arena.line_names.market"))
    end

    def held(label, points, symbol:)
      benchmark(label, points, name: I18n.t("arena.line_names.held", symbol: symbol))
    end

    def even_split(label, points, name: I18n.t("arena.line_names.even_split"))
      line(label, points, color: EVEN_SPLIT_COLOR, name: name).merge(borderWidth: 1.5)
    end

    # Takes the place of the equal split: a result never has both.
    def untouched(points)
      even_split(I18n.t("arena.backtests.summary.untouched"), points, name: I18n.t("arena.line_names.untouched"))
    end

    def options(format, y_axis: {})
      { scales: { y: { ticks: { format: format } }.merge(y_axis) } }
    end
  end
end
