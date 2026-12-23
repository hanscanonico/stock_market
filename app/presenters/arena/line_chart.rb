# frozen_string_literal: true

module Arena
  # Chart.js payloads for the Arena's line charts. A colour belongs to an entity, whatever its rank;
  # the set is checked for colour-blind separation on --paper-soft.
  module LineChart
    BENCHMARK_COLOR = "#5A5752" # --ink-muted
    EVEN_SPLIT_COLOR = "#C27A12"
    AGENT_COLOR = Charts::OptionsBuilderService::EMERALD
    WINNER_COLOR = "#0A0A0A" # --ink: no other hue stays apart from all of the set
    STRATEGY_COLORS = {
      "claude_opus" => "#0F7A4D", "claude_sonnet" => "#3572C6", "claude_haiku" => "#C27A12",
      "random_monkey" => "#9A4FA8"
    }.freeze
    MONEY = { style: "currency", currency: "USD", currencyDisplay: "narrowSymbol", maximumFractionDigits: 0 }.freeze
    PERCENT = { style: "percent", minimumFractionDigits: 1, maximumFractionDigits: 1 }.freeze

    LOCALES = { en: "en-US", fr: "fr-FR" }.freeze

    module_function

    def color_for(strategy_key)
      STRATEGY_COLORS.fetch(strategy_key, AGENT_COLOR)
    end

    # The axis gives each label the same width, so days without a value have to keep their place.
    def every_day(dates) = (dates.min..dates.max).to_a

    def payload(dates, lines)
      { labels: dates.map { |date| I18n.l(date, format: :chart) }, datasets: lines }
    end

    def line(label, points, color: AGENT_COLOR)
      { label: label, data: points, borderColor: color, backgroundColor: color, borderWidth: 2, pointRadius: 0,
        pointHoverRadius: 4, spanGaps: true }
    end

    def winner(agent, points)
      line(agent.name, points, color: STRATEGY_COLORS.fetch(agent.strategy_key, WINNER_COLOR)).merge(borderWidth: 3)
    end

    def benchmark(label, points)
      line(label, points, color: BENCHMARK_COLOR).merge(borderWidth: 1.5, borderDash: [6, 4])
    end

    def even_split(label, points)
      line(label, points, color: EVEN_SPLIT_COLOR).merge(borderWidth: 1.5)
    end

    def options(format, y_axis: {})
      { responsive: true, maintainAspectRatio: false, locale: LOCALES.fetch(I18n.locale),
        interaction: { mode: "index", intersect: false },
        scales: { x: { grid: { display: false }, ticks: { maxTicksLimit: 8, maxRotation: 0, autoSkipPadding: 16 } },
                  y: { ticks: { format: format, maxTicksLimit: 6 } }.merge(y_axis) },
        plugins: { legend: { position: "bottom", labels: { usePointStyle: true, pointStyle: "line" } } } }
    end
  end
end
