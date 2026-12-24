# frozen_string_literal: true

module Charts
  class OptionsBuilderService
    include Callable

    # Comparisons use slate: terracotta would read as "loss".
    EMERALD      = "rgb(14, 92, 58)"
    TERRACOTTA   = "rgb(169, 50, 38)"
    SLATE        = "rgb(44, 82, 130)"
    FILL_OPACITY = 0.18

    def initialize(title:, y_axis_label:, number_format:, begin_at_zero: false, enable_zoom: true)
      @title = title
      @y_axis_label = y_axis_label
      @number_format = number_format
      @begin_at_zero = begin_at_zero
      @enable_zoom = enable_zoom
    end

    def call
      {
        responsive: true,
        maintainAspectRatio: false,
        animation: false,
        interaction: interaction_options,
        scales: scales_options,
        plugins: plugins_options
      }
    end

    private

    def interaction_options
      {
        intersect: false,
        mode: "index"
      }
    end

    def scales_options
      {
        x: x_scale_options,
        y: y_scale_options
      }
    end

    def x_scale_options
      {
        display: true,
        title: {
          display: true,
          text: "Date"
        }
      }
    end

    def y_scale_options
      {
        display: true,
        title: {
          display: true,
          text: @y_axis_label
        },
        beginAtZero: @begin_at_zero,
        ticks: { format: @number_format }
      }
    end

    def plugins_options
      options = {
        title: title_options,
        legend: legend_options,
        tooltip: tooltip_options
      }
      options[:zoom] = zoom_options if @enable_zoom
      options
    end

    def title_options
      {
        display: true,
        text: @title
      }
    end

    def legend_options
      {
        display: true,
        position: "top"
      }
    end

    def tooltip_options
      {
        mode: "index",
        intersect: false
      }
    end

    # The wheel alone scrolls the page. A pinch on a trackpad comes as a turn of the wheel with Ctrl.
    def zoom_options
      {
        zoom: {
          wheel: {
            enabled: true,
            speed: 0.1,
            modifierKey: "ctrl"
          },
          pinch: {
            enabled: true
          },
          drag: {
            enabled: false
          },
          mode: "x"
        },
        pan: {
          enabled: true,
          mode: "x",
          threshold: 5
        },
        limits: {
          x: { min: "original", max: "original" }
        }
      }
    end
  end
end
