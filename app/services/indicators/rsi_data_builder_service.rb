# frozen_string_literal: true

module Indicators
  class RsiDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-rsi-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(239, 68, 68)",
      14 => "rgb(14, 165, 233)",
      21 => "rgb(168, 85, 247)",
      25 => "rgb(251, 146, 60)"
    }.freeze

    private

    def calculator_class = RsiCalculatorService
    def colors           = COLORS
    def label_prefix     = "RSI"
    def pane             = "rsi"
  end
end
