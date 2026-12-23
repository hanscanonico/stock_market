# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::GoldShareService do
  subject(:result) { described_class.call(stocks: "SPY", gold: "GLD") }

  let(:stocks) { create(:etf, symbol: "SPY") }
  let(:gold) { create(:etf, symbol: "GLD") }

  # Month-end closes from December 2018 to January 2024, at 100 unless their year says otherwise.
  def seed(asset, closes = {})
    dates = Array.new(62) { |i| (Date.new(2018, 12, 1) >> i).end_of_month }
    seed_asset_values(asset, dates) { |date, _i| { close: closes.fetch(date.year, 100) } }
  end

  it "compares stocks alone with a mix put back to a tenth in gold each year", :aggregate_failures do
    seed(stocks, { 2019 => 200 })
    seed(gold)

    # The mix reaches 1.9, goes back to a tenth in gold, then falls with stocks: 1.9 * 0.55.
    row = result.rows.sole
    expect(row).to have_attributes(year: 2019, stocks_alone: have_attributes(yearly_return: 0, worst_fall: 50))
    expect(row.with_gold.yearly_return).to be_within(0.0001).of((((1.9 * 0.55)**0.2) - 1) * 100)
    expect(row.with_gold.worst_fall).to be_within(0.0001).of(45)
    expect(result).to have_attributes(last_year: 2023, smaller_falls: 1, higher_returns: 1)
  end

  it "doesn't count a difference the table rounds away", :aggregate_failures do
    seed(stocks, { 2021 => 99.9 })
    seed(gold, { 2022 => 100.1, 2023 => 100.1, 2024 => 100.1 })

    expect(result.rows.sole.with_gold.yearly_return).to be > result.rows.sole.stocks_alone.yearly_return
    expect(result.rows.sole.with_gold.worst_fall).to be < result.rows.sole.stocks_alone.worst_fall
    expect(result).to have_attributes(smaller_falls: 0, higher_returns: 0)
  end

  it "has nothing to show without gold prices" do
    seed(stocks)
    gold

    expect(result).to be_nil
  end
end
