# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockPicksRaces::RaceSession do
  def list(*symbols) = Data.define(:symbols).new(symbols: symbols)

  def priced(dates)
    dates.each { |symbol, day| create(:stock, symbol: symbol, current_price_date: Date.parse(day)) }
  end

  def date(*lists) = described_class.new(lists, index: "SPY", today: Date.new(2027, 1, 6)).date

  before { priced("SPY" => "2027-01-05", "A" => "2027-01-05", "B" => "2027-01-05", "C" => "2027-01-05") }

  it "starts the race once most lists have every stock at the index's session" do
    priced("LATE" => "2026-12-31")

    expect(date(list("A"), list("B", "LATE"), list("C"))).to eq(Date.new(2027, 1, 5))
  end

  it "waits while most lists have a stock behind" do
    priced("LATE" => "2026-12-31", "SLOW" => "2027-01-04")

    expect(date(list("A"), list("B", "LATE"), list("C", "SLOW"))).to eq(Date.new(2027, 1, 4))
  end

  it "waits for the index" do
    Asset.find_by(symbol: "SPY").update!(current_price_date: Date.new(2027, 1, 4))

    expect(date(list("A"), list("B"))).to eq(Date.new(2027, 1, 4))
  end

  it "leaves out a stock that stopped trading, or that was bought for cash" do
    priced("GONE" => "2026-12-21", "TK" => "2027-01-04")
    stub_const("AssetTakeover::REGISTRY",
               { "TK" => AssetTakeover.new(symbol: "TK", closed_on: Date.new(2027, 1, 5), cash_per_share: 15) })

    expect(date(list("A", "GONE"), list("B", "TK"))).to eq(Date.new(2027, 1, 5))
  end

  it "leaves out a stock that has no price yet" do
    create(:stock, symbol: "NEW", current_price_date: nil)

    expect(date(list("A", "NEW"))).to eq(Date.new(2027, 1, 5))
  end
end
