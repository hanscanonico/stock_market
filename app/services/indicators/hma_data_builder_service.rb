# frozen_string_literal: true

module Indicators
  class HmaDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-hma-* tokens in 00-design-tokens.css
    COLORS = {
      20 => "rgb(236, 72, 153)",
      50 => "rgb(20, 184, 166)",
      100 => "rgb(250, 204, 21)",
      200 => "rgb(99, 102, 241)"
    }.freeze

    private

    def calculator_class = HmaCalculatorService
    def colors           = COLORS
    def label_prefix     = "HMA"
  end
end
