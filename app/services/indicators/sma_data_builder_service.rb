# frozen_string_literal: true

module Indicators
  class SmaDataBuilderService < PeriodBuilderBaseService
    COLORS = {
      20 => "rgb(255, 165, 0)",
      50 => "rgb(153, 102, 255)",
      100 => "rgb(255, 99, 132)",
      200 => "rgb(54, 162, 235)"
    }.freeze

    private

    def calculator_class = SmaCalculatorService
    def colors           = COLORS
    def label_prefix     = "SMA"
  end
end
