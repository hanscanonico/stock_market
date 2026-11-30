# frozen_string_literal: true

module Indicators
  class FisherTransformDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = FisherTransformCalculatorService
    def kind             = :fisher_transform
    def label_prefix     = "Fisher"
    def pane             = "fisher_transform"
  end
end
