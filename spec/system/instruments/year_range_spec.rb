# frozen_string_literal: true

require "rails_helper"

RSpec.describe "52-week range on an instrument page" do
  let(:stock) { create(:stock, symbol: "NKE", name: "Nike Inc.", currency: "USD") }

  before { driven_by(:rack_test) }

  def seed_closes(closes_by_age)
    seed_asset_values(stock, closes_by_age.keys.map { |age| Date.current - age }) do |_date, i|
      { close: closes_by_age.values[i] }
    end
  end

  def year_range = find(".key-figure", text: "52").text.squish

  context "with a year of closes" do
    before { seed_closes(360 => 60.0, 200 => 80.0, 100 => 40.0, 1 => 50.0) }

    it "says where the last close stands between the year's low and high", :aggregate_failures do
      visit instrument_path("NKE")

      expect(year_range).to eq("52-week range (adjusted closes) $40.00 to $80.00 37.50% below the high")
      expect(find(".key-figure:last-child .price-range-track")["style"]).to eq("--at: 0.25")
    end

    it "keeps the range whatever dates the chart shows" do
      visit instrument_path("NKE", start_date: Date.current - 10, end_date: Date.current)

      expect(year_range).to include("$40.00 to $80.00")
    end

    it "reads in French" do
      visit "/fr/instruments/NKE"

      expect(year_range).to eq("Fourchette sur 52 semaines (clôtures ajustées) 40,00 $ à 80,00 $ 37,50 % sous le plus haut")
    end
  end

  it "claims no dividend adjustment for an index" do
    index = create(:index, symbol: "^GSPC", name: "S&P 500", currency: "USD")
    seed_asset_values(index, [Date.current - 360, Date.current - 1]) { |_date, i| { close: [5000.0, 6000.0][i] } }
    visit instrument_path("^GSPC")

    expect(year_range).to eq("52-week range (closes) 5,000.00 to 6,000.00 At the high")
  end

  it "tells the ends apart for a price under a cent" do
    seed_closes(360 => 0.007, 200 => 0.002868, 1 => 0.0035)
    visit instrument_path("NKE")

    expect(year_range).to eq("52-week range (adjusted closes) $0.002868 to $0.0070 50.00% below the high")
  end

  it "stays silent for a stock with less than a year of closes" do
    seed_closes(100 => 40.0, 1 => 50.0)
    visit instrument_path("NKE")

    expect(page).to have_text("$50.00").and have_no_text("52-week")
  end
end
