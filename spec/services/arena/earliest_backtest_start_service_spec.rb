# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::EarliestBacktestStartService do
  let(:first_day) { Date.new(2025, 1, 6) }

  def start_of(strategy_key, config = {})
    described_class.call(agent: Arena::Agent.new(strategy_key: strategy_key, horizon: "continuous", config: Arena::StrategyRegistry.config_for(strategy_key, config)))
  end

  def fund(symbol, from)
    days = (from..Date.new(2025, 12, 31)).select(&:on_weekday?)
    seed_asset_values(create(:etf, symbol: symbol), days) { |_day, i| { close: 100 + i, volume: 1_000 + i } }
  end

  it "waits for the second bar of every part of a mix" do
    fund("SPY", first_day)
    fund("IEF", first_day + 28)

    expect(start_of("fixed_mix", mix_config("year", "SPY" => 60, "IEF" => 40))).to eq(first_day + 29)
  end

  context "with a rotation" do
    before do
      fund("SPY", first_day)
      fund("VEU", first_day + 30) # a Wednesday
      fund("BND", first_day + 200)
    end

    def rotation_start(**) = start_of("rotation", { "symbols" => %w[SPY VEU], "top_n" => 1, "months" => 2, "refuge" => "cash", ** }.stringify_keys)

    it "waits until as many assets as it holds have its months of prices", :aggregate_failures do
      expect(rotation_start).to eq(Date.new(2025, 3, 6))
      expect(rotation_start(top_n: 2)).to eq(Date.new(2025, 4, 7)) # two months to the day is a Saturday
      expect(rotation_start(months: 12)).to be_nil
    end

    it "doesn't wait for what it falls back on" do
      expect(rotation_start(refuge: "BND")).to eq(rotation_start)
    end

    it "gives a day on which the strategy finds something to hold, and the day before it doesn't", :aggregate_failures do
      strategy = Arena::Agent.new(strategy_key: "rotation", config: { "symbols" => %w[SPY VEU], "top_n" => 2, "months" => 2 }).strategy
      held = [Date.new(2025, 4, 4), Date.new(2025, 4, 7)].map do |day|
        strategy.targets(Asset.order(:id).to_a, market: Arena::StoredMarket.new, on: day).keys.map(&:symbol)
      end

      expect(held).to match([%w[SPY], contain_exactly("SPY", "VEU")])
    end
  end

  context "with a rule that reads another instrument" do
    def on_qqq(period)
      { "symbols" => ["TQQQ"], "buy" => [{ "indicator_kind" => "price", "comparator" => "is_above", "compare_kind" => "sma",
                                           "compare_period" => period, "compare_output" => "value", "watch" => "QQQ" }] }
    end

    it "waits for the instrument's own history, and for the asset's only as long as the asset's own rules need", :aggregate_failures do
      fund("TQQQ", first_day)
      fund("QQQ", Date.new(2024, 6, 3))
      expect(start_of("custom_rules", on_qqq(100))).to eq(Date.new(2025, 2, 3)) # the asset's month of ranking

      Asset.find_by(symbol: "QQQ").asset_values.where(date: ...Date.new(2025, 2, 10)).delete_all
      expect(start_of("custom_rules", on_qqq(20))).to eq(Date.new(2025, 3, 14))
    end

    it "has none while the instrument has no prices" do
      fund("TQQQ", first_day)
      create(:etf, symbol: "QQQ")

      expect(start_of("custom_rules", on_qqq(2))).to be_nil
    end
  end
end
