# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ChartDatasetsService do
  let(:stock) { build_stubbed(:stock) }

  def bars(closes)
    closes.each_with_index.map do |close, i|
      build_stubbed(:stock_value, asset: stock, date: Date.new(2026, 1, 1) + i, close: close,
                                  open: close, high: close + 1, low: close - 1)
    end
  end

  def render(kind, closes, periods: nil, params: {})
    described_class.call(config: IndicatorConfig::REGISTRY.fetch(kind), asset_values: bars(closes),
                         periods: periods, params: params)
  end

  def stub_series(kind, series)
    allow(IndicatorConfig::REGISTRY.fetch(kind).calculator).to receive(:call).and_return(series)
  end

  describe "a histogram coloured by sign" do
    it "paints bars at or above zero up and below zero down, keeping gaps up" do
      stub_series(:macd, macd: [nil, 1.0, 1.0], signal: [nil, 1.0, 1.0], histogram: [nil, 0.0, -0.5])

      histogram = render(:macd, [1, 2, 3], periods: [26]).last

      expect(histogram).to eq(label: "Histogram", type: "bar", data: [nil, 0.0, -0.5], borderWidth: 0,
                              backgroundColor: ["rgba(34, 197, 94, 0.6)", "rgba(34, 197, 94, 0.6)",
                                                "rgba(239, 68, 68, 0.6)"])
    end
  end

  describe "a histogram coloured by change" do
    it "compares each bar with the last non-empty one before it" do
      stub_series(:awesome_oscillator, value: [nil, -2.0, -1.0, nil, -3.0, -3.0])

      colors = render(:awesome_oscillator, [1, 2, 3, 4, 5, 6]).sole[:backgroundColor]

      up = "rgba(34, 197, 94, 0.7)"
      down = "rgba(239, 68, 68, 0.7)"
      expect(colors).to eq([up, up, up, up, down, up])
    end
  end

  describe "labels" do
    it "suffixes each period's datasets with the period, in period order" do
      labels = render(:stochastic, Array.new(30) { |i| 100.0 + i }, periods: [9, 14]).pluck(:label)

      expect(labels).to eq(["Stoch %K 9", "Stoch %D 9", "Stoch %K 14", "Stoch %D 14"])
    end

    it "leaves a fixed-period indicator's labels as declared" do
      labels = render(:ppo, Array.new(40) { |i| 100.0 + i }, periods: [26]).pluck(:label)

      expect(labels).to eq(["PPO (12,26,9)", "Signal (9)", "Histogram"])
    end
  end

  describe "line colours" do
    it "draws a line in its period's colour unless the line fixes its own" do
      colors = render(:adx, Array.new(40) { |i| 100.0 + i }, periods: [14]).pluck(:label, :borderColor)

      expect(colors).to eq([["ADX 14", "rgb(59, 130, 246)"], ["+DI 14", "rgb(34, 197, 94)"],
                            ["-DI 14", "rgb(239, 68, 68)"]])
    end
  end

  it "passes the indicator's params to its calculator" do
    stub_series(:supertrend, value: [nil])

    render(:supertrend, [1], params: { atr_period: "14" })

    expect(Indicators::SupertrendCalculatorService).to have_received(:call)
      .with(hash_including(params: { atr_period: 14, multiplier: 3.0 }))
  end

  it "returns no datasets for no periods" do
    expect(render(:sma, [1, 2, 3], periods: [])).to eq([])
  end
end
