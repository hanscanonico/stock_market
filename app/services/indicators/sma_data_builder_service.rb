# frozen_string_literal: true

module Indicators
  class SmaDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = SmaCalculatorService
    def kind             = :sma
    def label_prefix     = "SMA"
  end
end
