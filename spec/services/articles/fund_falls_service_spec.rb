# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::FundFallsService do
  subject(:result) { described_class.call(index: "^SP500TR", funds: %w[VYM JEPI], since: "2020-01-01") }

  let(:index) { create(:index, symbol: "^SP500TR", name: "S&P 500 with dividends reinvested") }
  let(:older) { create(:etf, symbol: "VYM") }
  let(:younger) { create(:etf, symbol: "JEPI") }

  # One close a day from January 1, 2024.
  def seed(asset, closes, from: 0)
    dates = closes.each_index.map { |i| Date.new(2024, 1, 1) + from + i }
    seed_asset_values(asset, dates) { |_date, i| { close: closes[i] } }
  end

  context "with two large falls and a fund that opened at the low of the first" do
    before do
      seed(index, [90, 100, 80, 100, 90, 100, 60, 70])
      seed(older, [50, 50, 30, 45, 40, 40, 30, 20])
      seed(younger, [12, 11, 10, 10, 11, 12], from: 2)
    end

    it "measures each fund between the index's own highs and lows", :aggregate_failures do
      expect(result.falls).to eq([Date.new(2024, 1, 2)..Date.new(2024, 1, 3), Date.new(2024, 1, 6)..Date.new(2024, 1, 7)])
      expect(result.index.changes.map { |change| change.round(4) }).to eq([-20, -40])
      expect(result.funds.map { |fund| [fund.series.symbol, fund.changes] }).to eq([["VYM", [-40, -25]], ["JEPI", [nil, 10]]])
      expect(result).to have_attributes(as_of: Date.new(2024, 1, 8), threshold: 15)
    end
  end

  it "gives no figure to a fund without a close on both days" do
    seed(index, [90, 100, 80, 79])
    seed(older, [100, 100, 90])

    expect(result.funds.sole.changes).to eq([nil])
  end

  it "has nothing to show without the index or without a fund", :aggregate_failures do
    expect(result).to be_nil
    seed(index, [90, 100, 80])
    expect(described_class.call(index: "^SP500TR", funds: %w[VYM], since: "2020-01-01")).to be_nil
  end

  it "has nothing to show without a large fall" do
    [index, older].each { |asset| seed(asset, [90, 100, 86]) }

    expect(result).to be_nil
  end
end
