# frozen_string_literal: true

module Indicators
  class KamaDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = KamaCalculatorService
    def kind             = :kama
    def label_prefix     = "KAMA"
  end
end
