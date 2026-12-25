# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Names of commodities in French" do
  before do
    driven_by(:rack_test)
    seed_asset_values(create(:commodity, symbol: "GC=F", name: "Gold"), [Date.current - 1]) { { open: 4000, close: 4000 } }
    create(:stock, symbol: "ABT", name: "Abbott Laboratories Corporation")
  end

  def symbols = all(".instrument-name .row-link").map { |link| link[:href].split("/").last }

  it "finds gold by its French name and calls it so on its page", :aggregate_failures do
    visit "/fr/instruments?search=or"
    expect(symbols).to eq(%w[GC=F ABT])

    visit "/fr/instruments/GC=F"
    expect(page).to have_css("h1", exact_text: "Or GC=F")
    expect(page).to have_title(/\AOr \(GC=F\)/)
    expect(page.html).not_to match(/\bGold\b/)
  end

  it "compares gold with silver under their French names", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("GC=F"), [Date.current - 30]) { { open: 2000, close: 2000 } }
    seed_asset_values(create(:commodity, symbol: "SI=F", name: "Silver"), [Date.current - 30, Date.current - 1]) { { open: 40, close: 40 } }
    visit "/fr/instruments/GC=F?compare_with=SI%3DF"

    expect(page).to have_text("Or a fait mieux que Argent")
    expect(page.html).not_to match(/\b(Gold|Silver)\b/)
  end

  it "keeps the English name on English pages", :aggregate_failures do
    visit "/instruments/GC=F"

    expect(page).to have_css("h1", exact_text: "Gold GC=F")
    expect(page).to have_title(/\AGold Price Today and Chart \(GC=F\)/)
  end
end
