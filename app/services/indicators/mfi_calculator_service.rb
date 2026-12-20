# frozen_string_literal: true

module Indicators
  class MfiCalculatorService
    include Callable

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      all_values = @warmup_values + @asset_values
      offset = @warmup_values.length

      return Array.new(@asset_values.size) if all_values.size < @period + 1

      mfi_all = compute_mfi(all_values)
      Array.new(@asset_values.size) { |idx| mfi_all[idx + offset] }
    end

    def compute_mfi(values)
      tp  = values.map { |v| (v.high.to_f + v.low.to_f + v.close.to_f) / 3.0 }
      rmf = tp.each_with_index.map { |price, idx| price * values[idx].volume.to_f }
      mfi = Array.new(values.size)

      values.each_with_index do |_, bar_idx|
        next if bar_idx < @period

        mfi[bar_idx] = mfi_at(tp, rmf, bar_idx)
      end

      mfi
    end

    def mfi_at(typical_prices, raw_money_flows, bar_idx)
      pos_flow, neg_flow = money_flows(typical_prices, raw_money_flows, bar_idx)
      return nil if neg_flow.zero? && pos_flow.zero?

      ratio_to_mfi(pos_flow, neg_flow)
    end

    def money_flows(typical_prices, raw_money_flows, bar_idx)
      pos = 0.0
      neg = 0.0
      @period.times do |offset|
        idx = bar_idx - @period + offset + 1
        if typical_prices[idx] > typical_prices[idx - 1]
          pos += raw_money_flows[idx]
        elsif typical_prices[idx] < typical_prices[idx - 1]
          neg += raw_money_flows[idx]
        end
      end
      [pos, neg]
    end

    def ratio_to_mfi(pos_flow, neg_flow)
      return 100.0 if neg_flow.zero?
      return 0.0   if pos_flow.zero?

      100.0 - (100.0 / (1.0 + (pos_flow / neg_flow)))
    end
  end
end
