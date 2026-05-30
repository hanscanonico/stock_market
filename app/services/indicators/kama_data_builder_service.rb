# frozen_string_literal: true

module Indicators
  class KamaDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-kama-* tokens in 00-design-tokens.css
    COLORS = {
      10 => "rgb(253, 186, 116)",
      20 => "rgb(251, 146, 60)",
      30 => "rgb(234, 88, 12)"
    }.freeze

    private

    def calculator_class = KamaCalculatorService
    def colors           = COLORS
    def label_prefix     = "KAMA"
  end
end
