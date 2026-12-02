# frozen_string_literal: true

module Indicators
  class WilliamsRDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = WilliamsRCalculatorService
    def kind             = :williams_r
    def label_prefix     = "Williams %R"
    def pane             = "williams_r"
  end
end
