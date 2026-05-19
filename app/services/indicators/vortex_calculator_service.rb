# frozen_string_literal: true

module Indicators
  class VortexCalculatorService
    include Callable

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @period        = period
    end

    def call
      all_data = ohlc(@warmup_values) + ohlc(@asset_values)
      size     = @asset_values.size
      offset   = @warmup_values.length

      return nil_result(size) if all_data.size < @period + 1

      vm_plus, vm_minus, tr = compute_components(all_data)

      vi_plus  = rolling_ratio(vm_plus, tr, @period)
      vi_minus = rolling_ratio(vm_minus, tr, @period)

      {
        vi_plus: vi_plus[offset..].first(size),
        vi_minus: vi_minus[offset..].first(size)
      }
    end

    private

    def nil_result(size)
      { vi_plus: Array.new(size), vi_minus: Array.new(size) }
    end

    def ohlc(values)
      values.map { |v| { high: v.high.to_f, low: v.low.to_f, close: v.close.to_f } }
    end

    def compute_components(data)
      vm_plus  = Array.new(data.size, 0.0)
      vm_minus = Array.new(data.size, 0.0)
      tr       = compute_tr(data)
      fill_vm(data, vm_plus, vm_minus)
      [vm_plus, vm_minus, tr]
    end

    def compute_tr(data)
      Array.new(data.size, 0.0).tap do |tr|
        data.each_with_index do |bar, i|
          tr[i] = if i.zero?
                    bar[:high] - bar[:low]
                  else
                    prev = data[i - 1]
                    [bar[:high] - bar[:low],
                     (bar[:high] - prev[:close]).abs,
                     (bar[:low]  - prev[:close]).abs].max
                  end
        end
      end
    end

    def fill_vm(data, vm_plus, vm_minus)
      data.each_with_index do |bar, i|
        next if i.zero?

        prev = data[i - 1]
        vm_plus[i]  = (bar[:high] - prev[:low]).abs
        vm_minus[i] = (bar[:low]  - prev[:high]).abs
      end
    end

    def rolling_ratio(numerator, denominator, period)
      Array.new(numerator.size).tap do |result|
        numerator.each_with_index do |_, i|
          next if i < period

          num = numerator[(i - period + 1)..i].sum
          den = denominator[(i - period + 1)..i].sum
          result[i] = den.zero? ? nil : num / den
        end
      end
    end
  end
end
