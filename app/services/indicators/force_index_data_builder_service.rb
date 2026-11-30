# frozen_string_literal: true

module Indicators
  class ForceIndexDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = ForceIndexCalculatorService
    def kind             = :force_index
    def label_prefix     = "FI"
    def pane             = "force_index"
  end
end
