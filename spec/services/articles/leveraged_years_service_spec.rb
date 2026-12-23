# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::LeveragedYearsService do
  subject(:result) { described_class.call(plain: "QQQ", leveraged: "TQQQ", times: 3) }

  # One close at the end of each year since 2019.
  def seed(symbol, closes)
    year_ends = closes.each_index.map { |i| Date.new(2019 + i, 12, 31) }
    seed_asset_values(create(:etf, symbol: symbol), year_ends) { |_date, i| { close: closes[i] } }
  end

  it "sets each full year beside three times the plain fund's change", :aggregate_failures do
    seed("QQQ", [100, 110, 99])
    seed("TQQQ", [100, 140, 91])

    expect(result.rows.map { |row| row.to_h.values }).to eq([[2020, 10.0, 30.0, 40.0], [2021, -10.0, -30.0, -35.0]])
    expect([result.plain.symbol, result.leveraged.symbol]).to eq(%w[QQQ TQQQ])
  end

  it "multiplies the change that the table shows, not the unrounded one" do
    seed("QQQ", [1000, 1010.4])
    seed("TQQQ", [100, 103])

    expect(result.rows.sole.multiplied).to eq(3.0)
  end

  it "counts the years below three times, and not a year that matches it", :aggregate_failures do
    seed("QQQ", [100, 110, 121, 133.1])
    seed("TQQQ", [100, 129, 167.7, 234.78])

    expect(result.rows.map(&:short?)).to eq([true, false, false])
    expect(result.short_count).to eq(1)
  end

  it "has nothing to show without the leveraged fund" do
    seed("QQQ", [100, 110])

    expect(result).to be_nil
  end
end
