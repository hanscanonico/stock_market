# frozen_string_literal: true

module Indicators
  class CmfDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = CmfCalculatorService
    def kind             = :cmf
    def label_prefix     = "CMF"
    def pane             = "cmf"
  end
end
