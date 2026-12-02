# frozen_string_literal: true

module Indicators
  class EmaDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = EmaCalculatorService
    def kind             = :ema
    def label_prefix     = "EMA"
  end
end
