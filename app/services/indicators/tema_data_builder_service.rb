# frozen_string_literal: true

module Indicators
  class TemaDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-tema-* tokens in 00-design-tokens.css
    COLORS = {
      20 => "rgb(168, 85, 247)",
      50 => "rgb(52, 211, 153)",
      100 => "rgb(251, 130, 44)",
      200 => "rgb(244, 63, 94)"
    }.freeze

    private

    def calculator_class = TemaCalculatorService
    def colors           = COLORS
    def label_prefix     = "TEMA"
  end
end
