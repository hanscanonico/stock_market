# frozen_string_literal: true

module Indicators
  class ChoppinessIndexDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = ChoppinessIndexCalculatorService
    def kind             = :choppiness_index
    def label_prefix     = "CHOP"
    def pane             = "choppiness_index"
  end
end
