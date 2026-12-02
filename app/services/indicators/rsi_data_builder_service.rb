# frozen_string_literal: true

module Indicators
  class RsiDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = RsiCalculatorService
    def kind             = :rsi
    def label_prefix     = "RSI"
    def pane             = "rsi"
  end
end
