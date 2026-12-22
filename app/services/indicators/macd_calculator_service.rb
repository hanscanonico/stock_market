# frozen_string_literal: true

module Indicators
  class MacdCalculatorService
    include Callable
    include SignalLineOscillator

    private

    def line_name = :macd

    def line_value(fast, slow) = fast - slow
  end
end
