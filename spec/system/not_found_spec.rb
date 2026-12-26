# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The page for a wrong address", :js do
  include UnderTheNavbar

  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    create(:stock, symbol: "AAPL", name: "Apple Inc.")
  end

  after { clear_emulated_width }

  it "leads from an unknown symbol to the search, in the page on a phone and in the header elsewhere", :aggregate_failures do
    visit "/instruments/ZZZZQ"
    expect(page).to have_css("h1", text: "No page for “ZZZZQ”")
    expect(find_by_id("navbar-search-field").value).to eq("ZZZZQ")
    expect(page).to have_no_css("main form")

    emulate_width(390)
    within("main") do
      expect(page).to have_field("q", with: "ZZZZQ")
      fill_in "q", with: "apple"
      click_button "Search"
    end
    expect(page).to have_current_path("/instruments/AAPL")
  end

  it "starts at its title for one who comes from far down a page", :aggregate_failures do
    visit articles_path
    page.execute_script("document.body.insertAdjacentHTML('beforeend', '<a href=\"/nope\">Broken</a>')")
    click_link "Broken"

    expect(page).to have_css("h1", text: "This page doesn't exist")
    expect(at_rest("window.scrollY")).to eq(0)
  end

  it "keeps French visitors on the French site", :aggregate_failures do
    visit "/fr/nope"
    expect(page).to have_css("h1", text: "Cette page n'existe pas")

    within("main") { click_link "Articles" }
    expect(page).to have_current_path("/fr/articles")
  end
end
