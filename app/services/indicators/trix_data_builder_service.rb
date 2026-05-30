# frozen_string_literal: true

module Indicators
  class TrixDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-trix-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(251, 130, 44)",
      14 => "rgb(108, 117, 230)",
      25 => "rgb(52, 211, 153)"
    }.freeze

    private

    def calculator_class = TrixCalculatorService
    def colors           = COLORS
    def label_prefix     = "TRIX"
    def pane             = "trix"
  end
end
