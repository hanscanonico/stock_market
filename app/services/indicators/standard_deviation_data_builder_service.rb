# frozen_string_literal: true

module Indicators
  class StandardDeviationDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-standard_deviation-* tokens in 00-design-tokens.css
    COLORS = {
      10 => "rgb(239, 68, 68)",
      20 => "rgb(14, 165, 233)",
      50 => "rgb(168, 85, 247)"
    }.freeze

    private

    def calculator_class = StandardDeviationCalculatorService
    def colors           = COLORS
    def label_prefix     = "StdDev"
    def pane             = "standard_deviation"
  end
end
