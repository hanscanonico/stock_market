# frozen_string_literal: true

module Indicators
  class MfiDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-mfi-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(239, 68, 68)",
      14 => "rgb(14, 165, 233)",
      21 => "rgb(168, 85, 247)"
    }.freeze

    private

    def calculator_class = MfiCalculatorService
    def colors           = COLORS
    def label_prefix     = "MFI"
    def pane             = "mfi"
  end
end
