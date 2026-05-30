# frozen_string_literal: true

module Indicators
  class AtrDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-atr-* tokens in 00-design-tokens.css
    COLORS = {
      7 => "rgb(16, 185, 129)",
      14 => "rgb(234, 88, 12)",
      21 => "rgb(99, 102, 241)",
      28 => "rgb(244, 114, 182)"
    }.freeze

    private

    def calculator_class = AtrCalculatorService
    def colors           = COLORS
    def label_prefix     = "ATR"
    def pane             = "atr"
    def data_key         = :value
  end
end
