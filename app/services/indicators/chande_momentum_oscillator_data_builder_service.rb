# frozen_string_literal: true

module Indicators
  class ChandeMomentumOscillatorDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = ChandeMomentumOscillatorCalculatorService
    def kind             = :chande_momentum_oscillator
    def label_prefix     = "CMO"
    def pane             = "chande_momentum_oscillator"
  end
end
