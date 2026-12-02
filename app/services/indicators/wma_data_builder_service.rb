# frozen_string_literal: true

module Indicators
  class WmaDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = WmaCalculatorService
    def kind             = :wma
    def label_prefix     = "WMA"
  end
end
