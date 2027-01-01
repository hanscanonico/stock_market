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
    # What stands for each in a dark conversation (ADR 0042), checked in the same way on #191919 and #30302E.
    DARK_COLORS = {
      AGENT_COLOR => "#3DA679", EVEN_SPLIT_COLOR => "#C7821C", WINNER_COLOR => "#F5F5F5", BENCHMARK_COLOR => "#AAA7A2",
      STRATEGY_COLORS["claude_opus"] => "#3DA679", STRATEGY_COLORS["claude_sonnet"] => "#5E9BEF",
      STRATEGY_COLORS["random_monkey"] => "#BF75CD"
    }.freeze
    BAND_COLOR = BENCHMARK_COLOR.sub("rgb(", "rgba(").sub(")", ", 0.14)").freeze # faint enough to see every line
    SAME_FALL = "same_fall"
    SAME_FALL_COLOR = STRATEGY_COLORS["claude_sonnet"] # never on the same chart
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
      last = payload[:labels].size - 1
      return payload if last < most

      kept = 0.step(last, last.fdiv(most - 1).ceil).to_a | [last]
      spans = [-1, *kept].each_cons(2).map { |before, day| (before + 1)..day }
      lines = payload[:datasets].map do |line|
        values = line[:data]
        line.merge(data: spans.map { |span| values[span.last] || values[span].compact.last })
      end
      { labels: payload[:labels].values_at(*kept), datasets: lines }
    end

    # The label is for the tooltip, the name for the end of the line: chart_line_names.js cuts a long one.
    def line(label, points, color: AGENT_COLOR, name: label)
      { label: label, name: name, data: points, borderColor: color, spanGaps: true }
    end

    # Days without a value, where chart_outage.js joins the two sides with dots.
    def across(outage, dates, line)
      outage ? line.merge(outage: [outage.from, outage.to].map { |date| dates.index(date) }) : line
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

    def held(label, points, asset:)
      benchmark(label, points, name: I18n.t("arena.line_names.held", asset: asset))
    end

    def even_split(label, points, name: I18n.t("arena.line_names.even_split"))
      line(label, points, color: EVEN_SPLIT_COLOR, name: name).merge(borderWidth: 1.5)
    end

    # Takes the place of the equal split: a result never has both.
    def untouched(points)
      even_split(I18n.t("arena.backtests.summary.untouched"), points, name: I18n.t("arena.line_names.untouched"))
    end

    # Off until asked for, its share picked once the fall was known: docs/adr/0062-a-mix-that-fell-as-much.md.
    def same_fall(mix, asset:)
      share = ActiveSupport::NumberHelper.number_to_percentage(mix.shown_share_pct, precision: 0)
      label = I18n.t("arena.backtests.same_fall.line", share: share, asset: asset)
      line(label, mix.values, color: SAME_FALL_COLOR, name: I18n.t("arena.line_names.same_fall", share: share))
        .merge(toggle: SAME_FALL, hidden: true, borderDash: [2, 3])
    end

    # Drawn under the other lines, which come first: the 95% line fills down to the 5% one before it.
    def band(low:, median:, high:)
      edge = { borderColor: BENCHMARK_COLOR, borderWidth: 0, spanGaps: true }
      [{ label: I18n.t("arena.monkeys.lines.low"), data: low, **edge },
       { label: I18n.t("arena.monkeys.lines.high"), data: high, fill: "-1", backgroundColor: BAND_COLOR, **edge },
       line(I18n.t("arena.monkeys.lines.median"), median, color: BENCHMARK_COLOR)
         .merge(borderDash: [2, 3], borderWidth: 1.5)]
    end

    def options(format, y_axis: {})
      { scales: { y: { ticks: { format: format } }.merge(y_axis) } }
    end
  end
end
