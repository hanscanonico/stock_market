# frozen_string_literal: true

module Arena
  # Chart.js payloads for the Arena's line charts. A colour belongs to an entity, whatever its rank;
  # the set is checked for colour-blind separation on --paper-soft.
  module LineChart
    BENCHMARK_COLOR = "#5A5752" # --ink-muted
    AGENT_COLOR = "#0F7A4D"
    STRATEGY_COLORS = {
      "claude_opus" => AGENT_COLOR, "claude_sonnet" => "#3572C6", "claude_haiku" => "#C27A12",
      "random_monkey" => "#9A4FA8"
    }.freeze
    MONEY = { style: "currency", currency: "USD", maximumFractionDigits: 0 }.freeze
    PERCENT = { style: "percent", minimumFractionDigits: 1, maximumFractionDigits: 1 }.freeze

    module_function

    def line(label, points, color: AGENT_COLOR)
      { label: label, data: points, borderColor: color, backgroundColor: color, borderWidth: 2, pointRadius: 0,
        pointHoverRadius: 4, spanGaps: true }
    end

    def benchmark(label, points)
      line(label, points, color: BENCHMARK_COLOR).merge(borderWidth: 1.5, borderDash: [6, 4])
    end

    def options(format)
      { responsive: true, maintainAspectRatio: false, locale: I18n.locale.to_s,
        interaction: { mode: "index", intersect: false },
        scales: { x: { grid: { display: false }, ticks: { maxTicksLimit: 8, maxRotation: 0 } },
                  y: { ticks: { format: format, maxTicksLimit: 6 } } },
        plugins: { legend: { position: "bottom", labels: { usePointStyle: true, pointStyle: "line" } } } }
    end
  end
end
