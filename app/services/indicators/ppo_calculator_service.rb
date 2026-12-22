# frozen_string_literal: true

module Indicators
  class PpoCalculatorService
    include Callable
    include SignalLineOscillator

    private

    def line_name = :ppo

    def line_value(fast, slow)
      100.0 * (fast - slow) / slow unless slow.zero?
    end
  end
end
