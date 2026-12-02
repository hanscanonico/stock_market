# frozen_string_literal: true

module Indicators
  class CciDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = CciCalculatorService
    def kind             = :cci
    def label_prefix     = "CCI"
    def pane             = "cci"
  end
end
