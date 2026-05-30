# frozen_string_literal: true

module Indicators
  class WmaDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-wma-* tokens in 00-design-tokens.css
    COLORS = {
      20 => "rgb(139, 92, 246)",
      50 => "rgb(6, 182, 212)",
      100 => "rgb(249, 115, 22)",
      200 => "rgb(16, 185, 129)"
    }.freeze

    private

    def calculator_class = WmaCalculatorService
    def colors           = COLORS
    def label_prefix     = "WMA"
  end
end
