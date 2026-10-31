# frozen_string_literal: true

module Indicators
  class PpoCalculatorService
    include Callable

    FAST   = 12
    SLOW   = 26
    SIGNAL = 9

    PpoValue = Struct.new(:close)

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      fast = EmaCalculatorService.call(asset_values: @asset_values, period: FAST,
                                       warmup_values: @warmup_values).fetch(:value)
      slow = EmaCalculatorService.call(asset_values: @asset_values, period: SLOW,
                                       warmup_values: @warmup_values).fetch(:value)

      ppo       = fast.zip(slow).map { |f, s| f && s && !s.zero? ? 100.0 * (f - s) / s : nil }
      signal    = compute_signal(ppo)
      histogram = ppo.zip(signal).map { |p, sg| p && sg ? p - sg : nil }

      { ppo: ppo, signal: signal, histogram: histogram }
    end

    private

    def compute_signal(ppo)
      non_nil_start = ppo.index { |v| !v.nil? }
      return Array.new(ppo.size) if non_nil_start.nil?

      non_nil_ppo = ppo[non_nil_start..]
      return Array.new(ppo.size) if non_nil_ppo.size < SIGNAL

      ppo_structs   = non_nil_ppo.map { |v| PpoValue.new(v) }
      signal_values = EmaCalculatorService.call(asset_values: ppo_structs, period: SIGNAL).fetch(:value)

      Array.new(non_nil_start) + signal_values
    end
  end
end
