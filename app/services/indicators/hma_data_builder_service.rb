# frozen_string_literal: true

module Indicators
  class HmaDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = HmaCalculatorService
    def kind             = :hma
    def label_prefix     = "HMA"
  end
end
