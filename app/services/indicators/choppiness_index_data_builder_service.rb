# frozen_string_literal: true

module Indicators
  class ChoppinessIndexDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-choppiness_index-* tokens in 00-design-tokens.css
    COLORS = {
      14 => "rgb(167, 139, 250)",
      20 => "rgb(139, 92, 246)",
      50 => "rgb(109, 40, 217)"
    }.freeze

    private

    def calculator_class = ChoppinessIndexCalculatorService
    def colors           = COLORS
    def label_prefix     = "CHOP"
    def pane             = "choppiness_index"
  end
end
