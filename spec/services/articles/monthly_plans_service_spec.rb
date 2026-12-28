# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::MonthlyPlansService do
  include ActiveSupport::Testing::TimeHelpers

  # Bitcoin trades at the weekend, and buys there on April 1, a Monday that the fund has not reached yet.
  before do
    travel_to(Date.new(2024, 4, 2))
    seed_asset_values(create(:etf, symbol: "FUND"), (Date.new(2024, 1, 1)..Date.new(2024, 3, 29)).select(&:on_weekday?)) { { close: 50 } }
    seed_asset_values(create(:crypto, symbol: "COIN-USD"), (Date.new(2024, 1, 1)..Date.new(2024, 4, 2)).to_a) do |date|
      { close: date < Date.new(2024, 3, 30) ? 10 : 90 }
    end
  end

  def plans(*symbols) = described_class.call(symbols: symbols, amount: 100, start_date: "2024-01-01")

  it "values both plans at the last close that both have, after as many purchases", :aggregate_failures do
    expect(plans("COIN-USD", "FUND").map { it.series.symbol }).to eq(%w[COIN-USD FUND])
    expect(plans("COIN-USD", "FUND").map(&:as_of).uniq).to eq([Date.new(2024, 3, 29)])
    expect(plans("COIN-USD", "FUND").flat_map(&:rows).map { [it.invested, it.value.to_f.round(2)] }).to eq([[300, 300], [300, 300]])
  end

  it "values a plan alone at its own last close" do
    expect(plans("COIN-USD").first.as_of).to eq(Date.new(2024, 4, 2))
  end

  it "leaves out what has no prices from that date, and is empty without any", :aggregate_failures do
    create(:stock, symbol: "NEW")

    expect(plans("FUND", "NEW").map { it.series.symbol }).to eq(["FUND"])
    expect(plans("NEW", "UNKNOWN")).to eq([])
  end
end
