# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlertsHelper do
  it "gives a value under ten cents the digits of the price beside it", :aggregate_failures do
    expect([0.00315733, -0.0000123456, 0.0502, 0.0, 29.99612, 1234.5].map { |value| helper.alert_number(value) })
      .to eq(%w[0.003157 -0.00001235 0.0502 0 29.9961 1,234.5])
    expect(helper.alert_number(nil)).to be_nil
  end

  describe "#alert_current_values" do
    def values(kind, *numbers, threshold: nil)
      sides = numbers.map do |number|
        spec = Indicators::IndicatorSpec.new(kind: kind, period: 14, params: {}, output: "value")
        IndicatorAlerts::CurrentValues::Side.new(spec: spec, value: number)
      end
      decimals = SmallNumber.decimals_apart([*numbers, threshold].compact)
      line = IndicatorAlerts::CurrentValues::Line.new(bar_date: Date.new(2026, 12, 24), sides: sides, decimals: decimals)
      helper.alert_current_values(line).scan(/ at ([\d.,]+\d)/).flatten
    end

    it "gives two decimals, or those that tell a value from what it is compared with", :aggregate_failures do
      expect(values("rsi", 57.0653, threshold: 70)).to eq(["57.07"])
      expect(values("rsi", 29.9991, threshold: 30)).to eq(["29.999"])
      expect(values("sma", 1167.0165, 1167.0198)).to eq(["1,167.017", "1,167.02"])
    end

    it "keeps the decimals of a small number" do
      expect(values("sma", 1.08124, 0.00315733)).to eq(["1.0812", "0.003157"])
    end
  end

  describe "#alert_indicator_options" do
    it "lists the price, then the indicators to start with, then the other groups" do
      configs = IndicatorConfig::REGISTRY.fetch_values(:atr, :rsi)
      groups = [["Good ones to start with", [["Relative Strength Index (RSI)", "rsi"]]], ["Volatility", [["Average True Range (ATR)", "atr"]]]]

      expect([helper.alert_indicator_options(configs), helper.alert_indicator_options(configs, include_price: true)])
        .to eq([groups, [["Price (close)", [["Price (close)", "price"]]], *groups]])
    end
  end

  describe "#alert_condition_summary" do
    def summary(**fields) = helper.alert_condition_summary(ScreenerCriteria.new(**fields.reverse_merge(output: "value")))

    it "starts with the price an indicator is compared with", :aggregate_failures do
      expect(summary(indicator_kind: "sma", period: 200, comparator: "crosses_below", compare_kind: "price"))
        .to eq("Price (close) crosses above SMA (200)")
      expect(summary(indicator_kind: "sma", period: 200, comparator: "is_above", compare_kind: "price"))
        .to eq("Price (close) is below SMA (200)")
    end

    it "leaves out a period nobody can choose" do
      expect(summary(indicator_kind: "macd", period: 26, output: "macd", comparator: "is_above", threshold: 0))
        .to eq("MACD line is above 0")
    end

    it "names an indicator once, with its period", :aggregate_failures do
      expect(summary(indicator_kind: "adx", period: 14, output: "adx", comparator: "is_above", threshold: 25))
        .to eq("ADX (14) is above 25")
      expect(summary(indicator_kind: "macd", output: "signal", comparator: "is_above", threshold: 0))
        .to eq("MACD Signal is above 0")
    end

    it "says which session a channel is of, as the price is compared with that of the one before", :aggregate_failures do
      channel = { indicator_kind: "donchian_channels", period: 20, output: "upper" }

      expect(summary(**channel, comparator: "crosses_below", compare_kind: "price"))
        .to eq("Price (close) crosses above DC (20) Upper band of the previous session")
      expect(summary(**channel, comparator: "is_above", threshold: 50)).to eq("DC (20) Upper band is above 50")
    end

    it "keeps the order of any other alert" do
      expect(summary(indicator_kind: "rsi", period: 14, comparator: "is_below", threshold: 30)).to eq("RSI (14) is below 30")
    end
  end
end
