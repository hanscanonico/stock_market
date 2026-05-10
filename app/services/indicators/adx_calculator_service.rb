# frozen_string_literal: true

module Indicators
  class AdxCalculatorService
    include Callable
    include WilderSmoothing

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      all_data = ohlc(@warmup_values) + ohlc(@asset_values)
      offset = @warmup_values.length
      return nil_result if all_data.size < @period

      result = compute_adx(all_data)

      size = @asset_values.size
      {
        adx: (0...size).map { |i| result[:adx][i + offset] },
        plus_di: (0...size).map { |i| result[:plus_di][i + offset] },
        minus_di: (0...size).map { |i| result[:minus_di][i + offset] }
      }
    end

    private

    def nil_result
      size = @asset_values.size
      { adx: Array.new(size), plus_di: Array.new(size), minus_di: Array.new(size) }
    end

    def ohlc(values)
      values.map { |v| { high: v.high.to_f, low: v.low.to_f, close: v.close.to_f } }
    end

    def compute_adx(data)
      dm_tr = compute_directional_movements(data)

      smooth_tr       = wilder_rma(dm_tr[:tr],       @period)
      smooth_plus_dm  = wilder_rma(dm_tr[:plus_dm],  @period)
      smooth_minus_dm = wilder_rma(dm_tr[:minus_dm], @period)

      plus_di  = directional_index(smooth_plus_dm,  smooth_tr)
      minus_di = directional_index(smooth_minus_dm, smooth_tr)
      dx_arr = compute_dx(plus_di, minus_di)
      adx    = smooth_adx(dx_arr)

      { adx: adx, plus_di: plus_di, minus_di: minus_di }
    end

    def compute_directional_movements(data)
      plus_dm  = Array.new(data.size, 0.0)
      minus_dm = Array.new(data.size, 0.0)
      tr_arr   = compute_tr(data)

      data.each_with_index do |bar, idx|
        next if idx.zero?

        prev           = data[idx - 1]
        up             = bar[:high] - prev[:high]
        down           = prev[:low] - bar[:low]
        plus_dm[idx]  = up.positive? && up > down ? up : 0.0
        minus_dm[idx] = down.positive? && down > up ? down : 0.0
      end

      { tr: tr_arr, plus_dm: plus_dm, minus_dm: minus_dm }
    end

    def compute_tr(data)
      Array.new(data.size, 0.0).tap do |tr_arr|
        data.each_with_index do |bar, idx|
          tr_arr[idx] = if idx.zero?
                          bar[:high] - bar[:low]
                        else
                          prev = data[idx - 1]
                          [bar[:high] - bar[:low], (bar[:high] - prev[:close]).abs,
                           (bar[:low] - prev[:close]).abs].max
                        end
        end
      end
    end

    def directional_index(smooth_dm, smooth_tr)
      smooth_dm.zip(smooth_tr).map do |dm, tr|
        next nil if dm.nil? || tr.nil? || tr.zero?

        100.0 * dm / tr
      end
    end

    def compute_dx(plus_di, minus_di)
      plus_di.zip(minus_di).map do |pd, md|
        next nil if pd.nil? || md.nil?

        sum = pd + md
        next nil if sum.zero?

        100.0 * (pd - md).abs / sum
      end
    end

    def smooth_adx(dx_arr)
      first_valid = dx_arr.index { |v| !v.nil? }
      return Array.new(dx_arr.size) if first_valid.nil?

      dx_slice = dx_arr[first_valid..].map { |v| v || 0.0 }
      return Array.new(dx_arr.size) if dx_slice.size < @period

      smoothed = wilder_rma(dx_slice, @period)

      Array.new(first_valid) + smoothed
    end
  end
end
