# frozen_string_literal: true

module Indicators
  class TemaDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = TemaCalculatorService
    def kind             = :tema
    def label_prefix     = "TEMA"
  end
end
