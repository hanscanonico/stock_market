# frozen_string_literal: true

module SignalLineOscillator
  FAST   = 12
  SLOW   = 26
  SIGNAL = 9

  Point = Struct.new(:close)

  def initialize(asset_values:, warmup_values: [])
    @asset_values  = asset_values
    @warmup_values = warmup_values
  end

  def call
    bars      = @warmup_values + @asset_values
    line      = ema(bars, FAST).zip(ema(bars, SLOW)).map { |fast, slow| line_value(fast, slow) if fast && slow }
    signal    = signal_series(line)
    histogram = line.zip(signal).map { |value, sig| value - sig if value && sig }

    series    = { line_name => line, :signal => signal, :histogram => histogram }
    series.transform_values { |values| values.drop(@warmup_values.size) }
  end

  private

  def ema(values, period)
    Indicators::EmaCalculatorService.call(asset_values: values, period: period).fetch(:value)
  end

  # A blank inside the line, where PPO's slow average is zero, enters the signal as 0.0.
  def signal_series(line)
    start = line.index { |value| !value.nil? }
    return Array.new(line.size) if start.nil?

    Array.new(start) + ema(line.drop(start).map { |value| Point.new(value) }, SIGNAL)
  end
end
