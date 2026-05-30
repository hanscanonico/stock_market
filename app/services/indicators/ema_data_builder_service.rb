# frozen_string_literal: true

module Indicators
  class EmaDataBuilderService < PeriodBuilderBaseService
    COLORS = {
      20 => "rgb(34, 197, 94)",
      50 => "rgb(220, 38, 38)",
      100 => "rgb(217, 70, 239)",
      200 => "rgb(120, 53, 15)"
    }.freeze

    private

    def calculator_class = EmaCalculatorService
    def colors           = COLORS
    def label_prefix     = "EMA"
  end
end
