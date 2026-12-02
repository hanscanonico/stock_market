# frozen_string_literal: true

module Indicators
  class AtrDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = AtrCalculatorService
    def kind             = :atr
    def label_prefix     = "ATR"
    def pane             = "atr"
  end
end
