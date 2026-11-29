# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Related instruments on instrument pages", type: :system do
  before do
    driven_by(:rack_test)
    create(:etf, symbol: "GLD", name: "SPDR Gold Shares").tap do |asset|
      create(:stock_value, asset: asset, date: Date.current, open: 150.0, close: 155.0)
    end
    create(:etf, symbol: "AGG", name: "iShares Core US Aggregate Bond ETF")
    create(:etf, symbol: "GLDX", name: "Gold Explorers ETF")
  end

  it "links the instruments its guides name and its alphabetical successor" do
    visit instrument_path("GLD")

    within(".asset-related") do
      expect(page).to have_css("h2", text: "Related instruments")
      expect(page).to have_link("iShares Core US Aggregate Bond ETF", href: instrument_path("AGG"))
      expect(page).to have_link("Gold Explorers ETF", href: instrument_path("GLDX"))
      expect(page).to have_no_link(href: instrument_path("GLD"))
    end
  end

  it "links to the French instrument pages in French" do
    visit "/fr/instruments/GLD"

    within(".asset-related") do
      expect(page).to have_css("h2", text: "Instruments associés")
      expect(page).to have_link(href: "/fr/instruments/AGG")
    end
  end
end
