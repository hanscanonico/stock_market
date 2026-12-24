# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Share button", :js do
  before do
    accept_cookie_consent
    page.driver.browser.execute_cdp("Browser.grantPermissions", permissions: %w[clipboardReadWrite clipboardSanitizedWrite])
    visit arena_backtest_path(create(:arena_backtest, :succeeded))
  end

  it "copies the address of a tested strategy and says so for a moment" do
    click_button "Share"

    expect(page).to have_button("Copied!")
    copied = page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")
    expect(copied).to eq(page.current_url)
    expect(page).to have_button("Share", wait: 5)
  end

  it "says Share again after two clicks in a row" do
    click_button "Share"
    click_button "Copied!"
    page.evaluate_async_script("setTimeout(arguments[0], 2500)")

    expect(page).to have_button("Share")
  end

  it "says Share again on the way back to a page left right after a click" do
    click_button "Share"
    expect(page).to have_button("Copied!")
    find(".navbar-logo").click
    expect(page).to have_no_button("Copied!")
    page.go_back

    expect(page).to have_button("Share")
  end

  it "says Share again on the way back to the dates of an instrument page changed right after a click" do
    seed_asset_values(create(:stock, symbol: "NKE"), [2.days.ago.to_date, 1.day.ago.to_date]) { { close: 50.0 } }
    visit instrument_path("NKE")
    open_chart_settings
    click_button "Share"
    expect(page).to have_button("Copied!")
    page.execute_script("addEventListener('turbo:load', () => { document.documentElement.dataset.loaded = '' })")
    click_button "Apply"
    expect(page).to have_css("html[data-loaded]")
    page.go_back
    expect(page).to have_current_path(instrument_path("NKE"))

    expect(page).to have_button("Share")
  end
end
