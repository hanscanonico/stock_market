# frozen_string_literal: true

module Indicators
  class DemaDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-dema-* tokens in 00-design-tokens.css
    COLORS = {
      20 => "rgb(239, 68, 68)",
      50 => "rgb(234, 88, 12)",
      100 => "rgb(34, 197, 94)",
      200 => "rgb(14, 165, 233)"
    }.freeze

    private

    def calculator_class = DemaCalculatorService
    def colors           = COLORS
    def label_prefix     = "DEMA"
  end
end
