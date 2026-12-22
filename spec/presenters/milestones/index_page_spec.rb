# frozen_string_literal: true

require "rails_helper"

RSpec.describe Milestones::IndexPage do
  subject(:markets) { described_class.build(locale: :en).markets.index_by(&:name) }

  def seed(symbol, *closes)
    seed_asset_values(create(:index, symbol: symbol), closes.each_index.map { |i| Date.new(2024, 1, 1) + (i * 10) }) { |_date, i| { close: closes[i] } }
  end

  it "steps through the levels that people quote for each market" do
    seed("^GSPC", 400, 2_100)
    seed("^NDX", 900, 11_000)
    seed("BTC-USD", 500, 21_000)
    seed("^FCHI", 1_900, 5_100)

    expect(markets.transform_values { |market| [market.rows.map(&:level), market.next_level] })
      .to eq("S&P 500" => [[2_000, 1_000], 3_000], "Nasdaq 100" => [[10_000, 5_000], 15_000],
             "Bitcoin" => [[20_000, 10_000], 30_000], "CAC 40" => [[5_000, 4_000, 3_000], 6_000])
  end

  it "counts the days since the level before, not since the first one" do
    seed("^GSPC", 900, 1_000, 1_500, 2_000, 2_500, 2_600, 3_000)

    expect(markets["S&P 500"].rows.map(&:days)).to eq([30, 20, nil])
  end
end
