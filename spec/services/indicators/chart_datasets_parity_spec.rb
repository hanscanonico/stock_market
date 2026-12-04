# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Chart datasets parity with the per-indicator builders" do
  bar = Struct.new(:date, :open, :high, :low, :close, :volume, :adj_close, keyword_init: true)
  rng = Random.new(32)
  price = 100.0
  bars = Array.new(700) do |i|
    open = price
    price = [price * (1 + 0.0007 + rng.rand(-0.03..0.03)), 1.0].max
    bar.new(date: Date.new(2020, 1, 1) + i, open: open, close: price, adj_close: price,
            high: [open, price].max * (1 + rng.rand(0.0..0.02)),
            low: [open, price].min * (1 - rng.rand(0.0..0.02)),
            volume: 1_000 + rng.rand(5_000))
  end
  warmup = bars.first(300)
  shown = bars.last(400)

  # pane is dropped by design; an empty borderDash draws the same as none.
  normalize = lambda do |datasets|
    datasets.map { |d| d.except(:pane).reject { |key, value| key == :borderDash && value == [] } }
  end

  IndicatorConfig::REGISTRY.each_value do |config|
    it "renders #{config.kind} exactly as its builder did" do
      periods = config.period_free? ? nil : config.periods
      params = config.resolve_params
      args = { asset_values: shown, warmup_values: warmup }
      args[:periods] = periods unless periods.nil?
      args[:params] = params if params.any?

      expected = normalize.call(config.builder.call(**args))
      actual = Indicators::ChartDatasetsService.call(config: config, asset_values: shown, warmup_values: warmup,
                                                     periods: periods, params: params)

      expect(actual).to eq(expected)
    end
  end
end
