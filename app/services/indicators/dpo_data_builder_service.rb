# frozen_string_literal: true

module Indicators
  class DpoDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = DpoCalculatorService
    def kind             = :dpo
    def label_prefix     = "DPO"
    def pane             = "dpo"
  end
end
