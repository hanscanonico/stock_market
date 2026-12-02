# frozen_string_literal: true

module Indicators
  class TrixDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = TrixCalculatorService
    def kind             = :trix
    def label_prefix     = "TRIX"
    def pane             = "trix"
  end
end
