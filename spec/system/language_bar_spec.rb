# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Language bar", :js do
  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    emulate_width(320)
  end

  after { clear_emulated_width }

  it "leads an English reader out of a French page, and is gone there", :aggregate_failures do
    visit "/fr/pricing"
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
    click_link "Read this page in English"

    expect(page).to have_current_path("/pricing").and have_css("h1", text: "Free to use")
    expect(page).to have_no_css(".language-bar")
  end

  it "follows the period chosen on a chart" do
    stock = create(:stock, symbol: "AAPL")
    seed_asset_values(stock, (1..40).map { it.days.ago.to_date }.reverse)
    visit "/fr/instruments/AAPL"
    within("#asset_content") { find("a[href*='range=1w']").click }

    expect(page).to have_css(".language-bar a[href$='/instruments/AAPL?range=1w']")
  end

  it "doesn't come back with the copy of the first page that Turbo shows while it loads", :aggregate_failures do
    visit "/fr/pricing"
    page.execute_script(<<~JS)
      window.previews = []
      addEventListener("turbo:render", () => {
        if (document.documentElement.hasAttribute("data-turbo-preview")) window.previews.push(document.querySelector(".language-bar").offsetHeight)
      })
      Turbo.visit("/fr/articles")
    JS
    expect(page).to have_current_path("/fr/articles").and have_no_css(".language-bar")
    page.execute_script("Turbo.visit('/fr/pricing')")

    expect(page).to have_css("h1", text: "L'essentiel est gratuit").and have_no_css("html[data-turbo-preview]")
    expect(page.evaluate_script("window.previews")).to eq([0])
  end
end
