# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::IndicatorSpec do
  describe "identity" do
    it "builds a stable spec_key from kind, period, params, and output" do
      spec = described_class.new(kind: "sma", period: 50, params: {}, output: "value")
      expect(spec.spec_key).to eq("sma|50||value")
    end

    it "orders params canonically so key order does not change the digest" do
      a = described_class.new(kind: "bollinger_bands", period: 20, params: { "b" => 2, "a" => 1 }, output: "upper")
      b = described_class.new(kind: "bollinger_bands", period: 20, params: { "a" => 1, "b" => 2 }, output: "upper")
      expect(a.params_digest).to eq(b.params_digest)
      expect(a).to eq(b)
    end

    it "treats specs differing only by output as distinct" do
      upper = described_class.new(kind: "bollinger_bands", period: 20, params: {}, output: "upper")
      lower = described_class.new(kind: "bollinger_bands", period: 20, params: {}, output: "lower")
      expect(upper).not_to eq(lower)
      expect([upper, lower, upper].uniq.size).to eq(2)
    end
  end

  it "keeps a channel read on the previous bar apart from the same channel, for alerts on both" do
    channel = { indicator_kind: "donchian_channels", period: 20, output: "upper" }
    against_price = described_class.left(build(:indicator_alert, **channel, threshold: nil, compare_kind: "price"))
    against_number = described_class.left(build(:indicator_alert, **channel, threshold: 50))

    expect(against_price).not_to eq(against_number)
  end

  describe ".left and .compare" do
    it "derives the subject spec from an alert" do
      alert = build(:indicator_alert, indicator_kind: "rsi", period: 14, output: "value")
      spec = described_class.left(alert)
      expect(spec.kind).to eq("rsi")
      expect(spec.period).to eq(14)
    end

    context "when the alert compares to a constant" do
      it "returns nil for the compare spec" do
        alert = build(:indicator_alert, threshold: 70, compare_kind: nil)
        expect(described_class.compare(alert)).to be_nil
      end
    end

    context "when the alert compares to another indicator" do
      it "derives the compare spec" do
        alert = build(:indicator_alert, :series_comparison)
        spec = described_class.compare(alert)
        expect(spec.kind).to eq("sma")
        expect(spec.period).to eq(50)
      end
    end
  end
end
