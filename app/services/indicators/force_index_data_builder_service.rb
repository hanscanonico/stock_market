# frozen_string_literal: true

module Indicators
  class ForceIndexDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-force_index-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(239, 68, 68)",
      13 => "rgb(14, 165, 233)",
      21 => "rgb(168, 85, 247)"
    }.freeze

    private

    def calculator_class = ForceIndexCalculatorService
    def colors           = COLORS
    def label_prefix     = "FI"
    def pane             = "force_index"
  end
end
