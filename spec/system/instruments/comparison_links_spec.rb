# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Comparison links on an instrument page" do
  let(:dates) { [Date.current - 30, Date.current - 1] }

  before do
    driven_by(:rack_test)
    { "NVDA" => "NVIDIA Corporation", "AMD" => "Advanced Micro Devices, Inc.", "ZTS" => "Zoetis Inc." }.each do |symbol, name|
      seed_asset_values(create(:stock, symbol: symbol, name: name, currency: "USD"), dates) { { open: 100, close: 100 } }
    end
  end

  def links = find(".asset-pairs").all("a").map(&:text)

  it "leads from a stock to the popular pairs we can compare it in", :aggregate_failures do
    visit "/instruments/NVDA"

    expect(links).to eq(["NVDA vs AMD", "Ranking: Magnificent Seven stocks", "Ranking: Semiconductor stocks", "Ranking: AI stocks", "Compare with another stock or ETF"])
    click_link "NVDA vs AMD"
    expect(page).to have_current_path("/compare/nvda-vs-amd")
  end

  it "keeps a pair that names the stock second" do
    visit "/instruments/AMD"

    expect(links.first).to eq("NVDA vs AMD")
  end

  it "leads from any US stock to the comparison form, already filled in", :aggregate_failures do
    visit "/fr/instruments/ZTS"

    expect(page).to have_css("h2", exact_text: "Comparer ZTS")
    click_link "Comparer avec une autre action ou un autre ETF"
    expect(page).to have_current_path("/fr/compare?first=ZTS")
    expect(page).to have_select("first", selected: "ZTS (Zoetis Inc.)")
  end

  it "leads to the ranking of the stock's group, and the ranking back to the stock", :aggregate_failures do
    visit "/fr/instruments/AMD"
    find("a", text: /\AClassement.: Actions des semi-conducteurs\z/).click

    expect(page).to have_current_path("/fr/stocks/semiconductors")
    click_link "NVIDIA Corporation"
    expect(page).to have_current_path("/fr/instruments/NVDA")
  end

  it "names no group for a stock that has none" do
    seed_asset_values(create(:stock, symbol: "PG", name: "Procter & Gamble", currency: "USD"), dates) { { open: 100, close: 100 } }
    visit "/instruments/PG"

    expect(links).to eq(["Compare with another stock or ETF"])
  end

  it "offers nothing for an instrument the comparison leaves out", :aggregate_failures do
    create(:stock, symbol: "MC.PA", name: "LVMH", currency: "EUR")
    create(:index, symbol: "^GSPC", name: "S&P 500", currency: "USD")

    ["MC.PA", "%5EGSPC"].each do |symbol|
      visit "/instruments/#{symbol}"
      expect(page).to have_no_css(".asset-pairs")
    end
  end
end
