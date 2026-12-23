# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A period without prices" do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before do
    driven_by(:rack_test)
    seed_asset_values(stock, [Date.new(2025, 1, 2), Date.new(2025, 1, 3)]) { { close: 100.0 } }
  end

  it "gives the first and last dates of our prices in place of an empty chart", :aggregate_failures do
    visit instrument_path(stock.symbol, start_date: "1950-01-01", end_date: "1960-01-01")
    expect(page).to have_text("We have no price for AAPL in this period. Our prices run from Jan 2, 2025 to Jan 3, 2025, on trading days only.")
    expect(page).to have_no_css(".chart-container")

    visit instrument_path(stock.symbol, start_date: "1950-01-01", end_date: "1960-01-01", locale: :fr)
    expect(page).to have_text("Nous n'avons aucun prix pour AAPL sur cette période. Nos prix vont du 2 janvier 2025 au 3 janvier 2025, jours de cotation uniquement.")
  end

  it "says that the dates are the wrong way round", :aggregate_failures do
    visit instrument_path(stock.symbol, start_date: "2025-01-03", end_date: "2025-01-02")
    expect(page).to have_text("The start date is after the end date").and have_no_css(".chart-container")

    visit instrument_path(stock.symbol, start_date: "2025-01-04", end_date: "2025-01-04")
    expect(page).to have_text("We have no price for AAPL in this period.")

    visit instrument_path(stock.symbol, start_date: "2025-01-03", end_date: "2025-01-03")
    expect(page).to have_css(".chart-container").and have_no_text("The start date is after the end date")
  end

  it "leads to all the prices, with the rest of the address kept", :aggregate_failures do
    visit "/instruments/AAPL?start_date=1950-01-01&end_date=1960-01-01&rsi_periods[]=14&host=example.org"
    click_link "Show all prices"

    expect(page).to have_css(".chart-container")
    expect(URI(page.current_url).then { |url| [url.host, url.query] }).to eq(["www.example.com", "host=example.org&rsi_periods%5B%5D=14"])
  end

  it "says that an asset has no price yet, with no link to them", :aggregate_failures do
    visit instrument_path(create(:stock, symbol: "NEW", name: "New Corp.").symbol, start_date: "2025-01-03", end_date: "2025-01-02")

    expect(page).to have_text("We have no price for New Corp. yet.")
    expect(page).to have_no_link("Show all prices")
  end
end
