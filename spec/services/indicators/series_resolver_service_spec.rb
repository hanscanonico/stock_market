# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::SeriesResolverService do
  let(:make_val) { ->(c) { instance_double(Assets::Value, close: c, high: c + 1, low: c - 1) } }
  let(:values) { (1..40).map { |i| make_val.call(100.0 + i) } }

  it "returns the close values for the price kind" do
    expect(described_class.call(asset_values: values.first(3), kind: "price")).to eq([101.0, 102.0, 103.0])
  end

  it "resolves a single-series indicator by its value output" do
    expect(described_class.call(asset_values: values.first(3), kind: "sma", period: 2).compact).to eq([101.5, 102.5])
  end

  it "resolves one output of a multi-output indicator by name" do
    expect(described_class.call(asset_values: values, kind: "bollinger_bands", period: 20, output: "middle").last)
      .to eq(130.5)
  end

  it "resolves an output that is only reachable through the definition" do
    series = described_class.call(asset_values: values, kind: "donchian_channels", period: 20, output: "upper")

    expect(series.last).to eq(141.0)
  end

  it "applies declared params submitted with string keys" do
    fast = described_class.call(asset_values: values, kind: "keltner_channels", params: { "ema_period" => "5" },
                                output: "middle")
    default = described_class.call(asset_values: values, kind: "keltner_channels", output: "middle")

    expect(fast.last).not_to eq(default.last)
  end

  it "raises for an unknown indicator" do
    expect { described_class.call(asset_values: [], kind: "nope") }.to raise_error(ArgumentError, /Unknown indicator/)
  end

  it "raises for an undeclared output" do
    expect { described_class.call(asset_values: values, kind: "macd", output: "nope") }.to raise_error(KeyError)
  end
end
