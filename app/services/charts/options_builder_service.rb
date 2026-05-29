# frozen_string_literal: true

module Charts
  class OptionsBuilderService
    include Callable

    # Canonical chart palette. Single source for both client-side (Stimulus)
    # and server-side (DataBuilderService) consumers. Slate is the second-series
    # color for comparisons — terracotta would read as "loss" in a finance UI.
    EMERALD         = "rgb(14, 92, 58)"
    EMERALD_FILL    = "rgba(14, 92, 58, 0.18)"
    TERRACOTTA      = "rgb(169, 50, 38)"
    TERRACOTTA_FILL = "rgba(169, 50, 38, 0.18)"
    SLATE           = "rgb(44, 82, 130)"
    SLATE_FILL      = "rgba(44, 82, 130, 0.18)"
    FILL_OPACITY    = 0.18

    def initialize(type: :stock_price, title: nil, y_axis_label: nil, begin_at_zero: false, enable_zoom: true)
      @type = type
      @title = title
      @y_axis_label = y_axis_label || default_y_axis_label
      @begin_at_zero = begin_at_zero
      @enable_zoom = enable_zoom
    end

    def call
      {
        responsive: true,
        maintainAspectRatio: false,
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
        beginAtZero: @begin_at_zero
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
        text: @title || default_title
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

    def zoom_options
      {
        zoom: {
          wheel: {
            enabled: true,
            speed: 0.1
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

    def default_title
      case @type
      when :investment_simulation
        "Investment Growth Over Time"
      else
        "Stock Price Chart"
      end
    end

    def default_y_axis_label
      case @type
      when :investment_simulation
        "Amount ($)"
      else
        "Price ($)"
      end
    end

    class << self
      def dataset_colors(type)
        case type
        when :comparison
          { border: SLATE,   background: SLATE_FILL }
        else # :main or default
          { border: EMERALD, background: EMERALD_FILL }
        end
      end

      def trend_colors(positive)
        if positive
          { border: EMERALD,    background: EMERALD_FILL }
        else
          { border: TERRACOTTA, background: TERRACOTTA_FILL }
        end
      end
    end
  end
end
