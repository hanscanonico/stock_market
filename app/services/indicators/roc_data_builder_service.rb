# frozen_string_literal: true

module Indicators
  class RocDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = RocCalculatorService
    def kind             = :roc
    def label_prefix     = "ROC"
    def pane             = "roc"
  end
end
