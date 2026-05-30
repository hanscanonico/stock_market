# frozen_string_literal: true

module Indicators
  class DpoDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-dpo-* tokens in 00-design-tokens.css
    COLORS = {
      10 => "rgb(239, 68, 68)",
      20 => "rgb(14, 165, 233)",
      50 => "rgb(168, 85, 247)"
    }.freeze

    private

    def calculator_class = DpoCalculatorService
    def colors           = COLORS
    def label_prefix     = "DPO"
    def pane             = "dpo"
  end
end
