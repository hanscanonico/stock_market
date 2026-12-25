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

  describe "the length of the numbers sent" do
    it "is cut to 6 decimals, or 12 below 1, on lines and bars alike", :aggregate_failures do
      stub_series(:macd, macd: [nil, 64.46700507614213, -1234.56789012345], signal: [0.0, -0.0000123456789012345, 1.0000004],
                         histogram: [nil, 64.46700507614213, 0.0000123456789012345])

      macd, signal, histogram = render(:macd, [1, 2, 3], periods: [26]).pluck(:data)

      expect(macd).to eq([nil, 64.467005, -1234.56789])
      expect(signal).to eq([0.0, -0.000012345679, 1.0])
      expect(histogram).to eq([nil, 64.467005, 0.000012345679])
    end

    it "does not change the colour of a bar" do
      stub_series(:awesome_oscillator, value: [5.0000002, 5.0000001, 5.0000003])

      expect(render(:awesome_oscillator, [1, 2, 3]).sole[:backgroundColor].uniq.size).to eq(2)
    end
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

    context "with bars before the window" do
      let(:config) { IndicatorConfig::REGISTRY.fetch(:awesome_oscillator) }
      let(:history) { bars(Array.new(50) { |i| 100.0 + i } + Array.new(10) { |i| 150.0 - (i * 3) }) }

      def chart_from(first)
        described_class.call(config: config, asset_values: history.drop(first),
                             warmup_values: history.take(first).last(config.warmup_rows)).sole
      end

      it "compares the first bar with the one before it", :aggregate_failures do
        chart = chart_from(55)
        a_bar_earlier = chart_from(54)

        expect(chart[:data].size).to eq(5)
        expect(chart[:data]).to eq(a_bar_earlier[:data].drop(1))
        expect(chart[:data].first).to be < a_bar_earlier[:data].first
        expect(chart[:backgroundColor]).to eq(["rgba(239, 68, 68, 0.7)"] * 5)
      end

      it "draws a line of the same indicator over the same bars" do
        line = config.datasets.sole.with(bars_by: nil, color: "rgb(0, 0, 0)")
        both = config.dup.tap { |copy| copy.datasets = [*config.datasets, line] }
        bar, drawn = described_class.call(config: both, asset_values: history.drop(55), warmup_values: history.take(55))

        expect(drawn[:data]).to eq(bar[:data])
      end

      it "leaves an indicator without such bars to start at the window" do
        vwap = IndicatorConfig::REGISTRY.fetch(:vwap)
        window = history.drop(55)

        expect(described_class.call(config: vwap, asset_values: window, warmup_values: history.take(55)))
          .to eq(described_class.call(config: vwap, asset_values: window))
      end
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

  it "names every file whose methods draw an indicator, so a cached chart follows them" do
    year = bars(Array.new(300) { |day| 100 + (10 * Math.sin(day / 7.0)) })
    used = Set.new
    trace = TracePoint.new(:call) { |call| used << call.path if call.path.start_with?(Rails.root.join("app").to_s) }

    trace.enable do
      IndicatorConfig::REGISTRY.each_value do |config|
        described_class.call(config: config, asset_values: year, periods: config.periods&.first(1))
      end
    end

    expect(used.size).to be > IndicatorConfig::REGISTRY.size
    expect([*used, Rails.root.join("config/indicators.yml").to_s] - described_class::FILES.map(&:to_s)).to be_empty
  end

  it "returns no datasets for no periods" do
    expect(render(:sma, [1, 2, 3], periods: [])).to eq([])
  end
end
