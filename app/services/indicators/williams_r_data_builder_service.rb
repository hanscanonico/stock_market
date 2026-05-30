# frozen_string_literal: true

module Indicators
  class WilliamsRDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-williams_r-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(239, 68, 68)",
      14 => "rgb(14, 165, 233)",
      21 => "rgb(168, 85, 247)",
      28 => "rgb(251, 146, 60)"
    }.freeze

    private

    def calculator_class = WilliamsRCalculatorService
    def colors           = COLORS
    def label_prefix     = "Williams %R"
    def pane             = "williams_r"
  end
end
