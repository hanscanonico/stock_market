# frozen_string_literal: true

module Indicators
  class KlingerCalculatorService
    include Callable

    # Investopedia standard: fast=34, slow=55, signal=13
    EMA_FAST   = 34
    EMA_SLOW   = 55
    EMA_SIGNAL = 13

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      all_values = @warmup_values + @asset_values
      size       = @asset_values.size
      return nil_result(size) if all_values.size < EMA_SLOW

      vf      = compute_volume_force(all_values)
      ko_line = ema_of(vf, EMA_FAST).zip(ema_of(vf, EMA_SLOW)).map { |f, s| f && s ? f - s : nil }
      sig     = compute_signal(ko_line)

      offset = @warmup_values.length
      { ko: ko_line[offset..].first(size), signal: sig[offset..].first(size) }
    end

    private

    def nil_result(size)
      { ko: Array.new(size), signal: Array.new(size) }
    end

    def compute_volume_force(values)
      dm_vals = values.map { |v| v.high.to_f - v.low.to_f }
      trend   = compute_trend(values.map { |v| v.high.to_f + v.low.to_f + v.close.to_f })
      cum_dm  = compute_cumulative_dm(dm_vals, trend)
      vf_at(values, dm_vals, cum_dm, trend)
    end

    def vf_at(values, dm_vals, cum_dm, trend)
      values.each_with_index.map do |bar, i|
        next 0.0 if cum_dm[i].zero?

        bar.volume.to_f * ((2.0 * (dm_vals[i] / cum_dm[i])) - 1).abs * trend[i] * 100.0
      end
    end

    def compute_trend(hlc_sum)
      Array.new(hlc_sum.size, 1).tap do |t|
        hlc_sum.each_with_index { |v, i| t[i] = v > hlc_sum[i - 1] ? 1 : -1 unless i.zero? }
      end
    end

    def compute_cumulative_dm(dm_vals, trend)
      Array.new(dm_vals.size).tap do |cum|
        cum[0] = dm_vals[0]
        dm_vals.each_with_index do |v, i|
          next if i.zero?

          cum[i] = trend[i] == trend[i - 1] ? cum[i - 1] + v : dm_vals[i - 1] + v
        end
      end
    end

    def ema_of(values, period)
      result = Array.new(values.size)
      return result if values.size < period

      result[period - 1] = values[0, period].sum / period.to_f
      k = 2.0 / (period + 1)
      (period...values.size).each do |i|
        result[i] = (values[i] * k) + (result[i - 1] * (1 - k))
      end
      result
    end

    def compute_signal(ko_line)
      first_valid = ko_line.index { |v| !v.nil? }
      return Array.new(ko_line.size) if first_valid.nil?

      ko_slice = ko_line[first_valid..].map { |v| v || 0.0 }
      return Array.new(ko_line.size) if ko_slice.size < EMA_SIGNAL

      Array.new(first_valid) + ema_of(ko_slice, EMA_SIGNAL)
    end
  end
end
