# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The page for a wrong address", :js do
  include_context "with the error pages visitors see"

  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    create(:stock, symbol: "AAPL", name: "Apple Inc.")
  end

  it "leads from an unknown symbol to the search", :aggregate_failures do
    visit "/instruments/ZZZZQ"
    expect(page).to have_css("h1", text: "No page for “ZZZZQ”")

    within("main") do
      fill_in "Search by symbol or name...", with: "apple"
      click_button "Search"
    end

    expect(page).to have_current_path("/instruments?search=apple")
    expect(page).to have_link("AAPL")
  end

  it "keeps French visitors on the French site", :aggregate_failures do
    visit "/fr/nope"
    expect(page).to have_css("h1", text: "Cette page n'existe pas")

    within("main") { click_link "Articles" }
    expect(page).to have_current_path("/fr/articles")
  end
end
