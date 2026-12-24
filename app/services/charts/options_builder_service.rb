# frozen_string_literal: true

module Charts
  # What a chart has of its own: chart_style.js holds the look they all share.
  class OptionsBuilderService
    include Callable

    # Comparisons use slate: terracotta would read as "loss".
    EMERALD      = "rgb(14, 92, 58)"
    TERRACOTTA   = "rgb(169, 50, 38)"
    SLATE        = "rgb(44, 82, 130)"
    INK_MUTED    = "rgb(90, 87, 82)"
    FILL_OPACITY = 0.18

    # The wheel alone scrolls the page. A pinch on a trackpad comes as a turn of the wheel with Ctrl.
    ZOOM = {
      zoom: { wheel: { enabled: true, modifierKey: "ctrl" }, pinch: { enabled: true }, mode: "x" },
      pan: { enabled: true, mode: "x", threshold: 5 },
      limits: { x: { min: "original", max: "original" } }
    }.freeze

    def initialize(number_format:, begin_at_zero: false, enable_zoom: true)
      @number_format = number_format
      @begin_at_zero = begin_at_zero
      @enable_zoom = enable_zoom
    end

    def call
      { scales: { y: { beginAtZero: @begin_at_zero, ticks: { format: @number_format } } },
        plugins: @enable_zoom ? { zoom: ZOOM } : {} }
    end
  end
end
