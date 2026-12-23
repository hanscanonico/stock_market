# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::RebalancingService do
  subject(:result) { described_class.call(stocks: "SPY", bonds: "AGG") }

  let(:stocks) { create(:etf, symbol: "SPY") }
  let(:bonds) { create(:etf, symbol: "AGG") }

  # Month-end closes from December 2018, at 100 unless their year says otherwise.
  def seed(asset, closes = {}, until_date: Date.new(2024, 1, 31))
    dates = Array.new(100) { |i| (Date.new(2018, 12, 1) >> i).end_of_month }.select { |date| date <= until_date }
    seed_asset_values(asset, dates) { |date, _i| { close: closes.fetch(date.year, 100) } }
  end

  it "compares both mixes over full years, falls included", :aggregate_failures do
    seed(stocks, { 2019 => 200 })
    seed(bonds)

    # Both reach 1.6. Then stocks halve: 1.6 * 0.7 = 1.12 rebalanced, 1.0 left alone.
    expect(result.rows.map(&:year)).to eq([2019])
    expect(result.rows.first.rebalanced.yearly_return).to be_within(0.0001).of(((1.12**0.2) - 1) * 100)
    expect(result.rows.first.rebalanced.worst_fall).to be_within(0.0001).of(30)
    expect(result.rows.first.untouched).to have_attributes(yearly_return: 0, worst_fall: 37.5)
    expect(result).to have_attributes(last_year: 2023, higher_returns: 0, deeper_falls: 1)
  end

  it "says how much of the untouched mix is in stocks at the end" do
    seed(stocks, { 2022 => 150, 2023 => 200, 2024 => 1 })
    seed(bonds)

    expect(result.final_stocks).to be_within(0.0001).of(75)
  end

  it "has a row for each start with at least five full years", :aggregate_failures do
    seed(stocks, { 2023 => 110, 2024 => 120 }, until_date: Date.new(2025, 1, 31))
    seed(bonds, until_date: Date.new(2025, 1, 31))

    expect(result.rows.map(&:year)).to eq([2019, 2020])
    expect(result.higher_returns).to eq(2)
  end

  it "starts again after a December without its last sessions" do
    [stocks, bonds].each do |fund|
      seed(fund, until_date: Date.new(2026, 1, 31))
      seed_asset_values(fund, [Date.new(2019, 12, 20), Date.new(2020, 1, 15)]) { |_date, _i| { close: 100 } }
      fund.asset_values.where(date: Date.new(2019, 12, 31)).delete_all
    end

    expect(result.rows.map(&:year)).to eq([2021])
  end

  it "ignores a day with a close for one of the two only" do
    seed(stocks)
    seed(bonds)
    seed_asset_values(stocks, [Date.new(2021, 6, 15)]) { |_date, _i| { close: 1 } }

    expect(result.rows.first.untouched.worst_fall).to eq(0)
  end

  it "has nothing to show with a December cut short, four full years or one fund", :aggregate_failures do
    seed(stocks)
    expect(described_class.call(stocks: "SPY", bonds: "AGG")).to be_nil

    seed(bonds)
    expect(described_class.call(stocks: "SPY", bonds: "AGG")).not_to be_nil
    bonds.asset_values.where(date: Date.new(2023, 12, 31)).update_all(date: Date.new(2023, 12, 20))
    expect(described_class.call(stocks: "SPY", bonds: "AGG")).to be_nil
  end
end
