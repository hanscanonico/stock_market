# frozen_string_literal: true

module Indicators
  class DemaDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = DemaCalculatorService
    def kind             = :dema
    def label_prefix     = "DEMA"
  end
end
