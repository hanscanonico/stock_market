# frozen_string_literal: true

module SignalLineOscillator
  include ExponentialSmoothing

  FAST   = 12
  SLOW   = 26
  SIGNAL = 9

  def initialize(asset_values:, warmup_values: [])
    @asset_values  = asset_values
    @warmup_values = warmup_values
  end

  def call
    line      = ema(closes, FAST).zip(ema(closes, SLOW)).map { |fast, slow| line_value(fast, slow) if fast && slow }
    signal    = ema(line, SIGNAL)
    histogram = line.zip(signal).map { |value, sig| value - sig if value && sig }

    series    = { line_name => line, :signal => signal, :histogram => histogram }
    series.transform_values { |values| values.drop(@warmup_values.size) }
  end

  private

  def closes = @closes ||= (@warmup_values + @asset_values).map { |bar| bar.close.to_f }
end
