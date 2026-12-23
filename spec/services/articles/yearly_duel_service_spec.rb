# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::YearlyDuelService do
  subject(:result) { described_class.call(first: "SPY", second: "EFA") }

  # One close at the end of each year, from the year given.
  def seed(symbol, closes, from: 2019)
    year_ends = closes.each_index.map { |i| Date.new(from + i, 12, 31) }
    seed_asset_values(create(:etf, symbol: symbol), year_ends) { |_date, i| { close: closes[i] } }
  end

  it "pairs the full years both funds have", :aggregate_failures do
    seed("SPY", [100, 110, 99, 99, 120])
    seed("EFA", [100, 95, 95.02, 110], from: 2020)

    expect(result.rows.map(&:year)).to eq([2021, 2022, 2023])
    expect(result.rows.first.to_h.values.map { |value| value.round(1) }).to eq([2021, -10.0, -5.0])
    expect([result.first.symbol, result.second.symbol]).to eq(%w[SPY EFA])
  end

  it "names the fund ahead, and neither if the rounded returns are equal", :aggregate_failures do
    seed("SPY", [100, 99, 99, 120, 121])
    seed("EFA", [100, 105, 105.02, 110, 130])

    expect(result.rows.map(&:leader)).to eq([:second, nil, :first, :second])
    expect(result.second_ahead).to eq(2)
  end

  %w[SPY EFA].permutation.each do |finished, stopped|
    it "leaves out the year that #{stopped} did not finish" do
      seed(finished, [100, 110, 120])
      seed(stopped, [100, 110])
      seed_asset_values(Asset.find_by_symbol(stopped), [Date.new(2021, 6, 30)]) { { close: 115 } }

      expect(result.rows.map(&:year)).to eq([2020])
    end
  end

  it "has nothing to show without both funds, or without a year they share", :aggregate_failures do
    expect(described_class.call(first: "SPY", second: "EFA")).to be_nil

    seed("SPY", [100, 110])
    expect(described_class.call(first: "SPY", second: "EFA")).to be_nil

    seed("EFA", [100, 110], from: 2021)
    expect(described_class.call(first: "SPY", second: "EFA")).to be_nil
  end
end
