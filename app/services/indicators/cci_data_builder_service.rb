# frozen_string_literal: true

module Indicators
  class CciDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-cci-* tokens in 00-design-tokens.css
    COLORS = {
      14 => "rgb(239, 68, 68)",
      20 => "rgb(14, 165, 233)",
      50 => "rgb(168, 85, 247)"
    }.freeze

    private

    def calculator_class = CciCalculatorService
    def colors           = COLORS
    def label_prefix     = "CCI"
    def pane             = "cci"
  end
end
