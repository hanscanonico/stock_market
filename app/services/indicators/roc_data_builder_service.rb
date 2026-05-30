# frozen_string_literal: true

module Indicators
  class RocDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-roc-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(239, 68, 68)",
      14 => "rgb(14, 165, 233)",
      25 => "rgb(168, 85, 247)"
    }.freeze

    private

    def calculator_class = RocCalculatorService
    def colors           = COLORS
    def label_prefix     = "ROC"
    def pane             = "roc"
  end
end
