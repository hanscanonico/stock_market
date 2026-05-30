# frozen_string_literal: true

module Indicators
  class FisherTransformDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-fisher_transform-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(239, 68, 68)",
      10 => "rgb(14, 165, 233)",
      14 => "rgb(168, 85, 247)"
    }.freeze

    private

    def calculator_class = FisherTransformCalculatorService
    def colors           = COLORS
    def label_prefix     = "Fisher"
    def pane             = "fisher_transform"
  end
end
