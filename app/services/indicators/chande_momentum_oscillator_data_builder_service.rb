# frozen_string_literal: true

module Indicators
  class ChandeMomentumOscillatorDataBuilderService < PeriodBuilderBaseService
    # Keep in sync with --color-chande_momentum_oscillator-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(250, 204, 21)",
      14 => "rgb(234, 179, 8)",
      20 => "rgb(161, 98, 7)"
    }.freeze

    private

    def calculator_class = ChandeMomentumOscillatorCalculatorService
    def colors           = COLORS
    def label_prefix     = "CMO"
    def pane             = "chande_momentum_oscillator"
  end
end
