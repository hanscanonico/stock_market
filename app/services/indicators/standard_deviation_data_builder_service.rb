# frozen_string_literal: true

module Indicators
  class StandardDeviationDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = StandardDeviationCalculatorService
    def kind             = :standard_deviation
    def label_prefix     = "StdDev"
    def pane             = "standard_deviation"
  end
end
