# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Share button", :js do
  before do
    accept_cookie_consent
    page.driver.browser.execute_cdp("Browser.grantPermissions", permissions: %w[clipboardReadWrite clipboardSanitizedWrite])
    visit arena_backtest_path(create(:arena_backtest, :succeeded))
  end

  # Both of its labels are in the page, and have_button would find the hidden one too.
  def have_share_button(label, **) = have_css(".share-button", exact_text: label, **)

  it "copies the address of a tested strategy and says so for a moment" do
    click_button "Share"

    expect(page).to have_share_button("Copied!")
    copied = page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")
    expect(copied).to eq(page.current_url)
    expect(page).to have_share_button("Share", wait: 5)
  end

  it "has screen readers say that the link is copied, once", :aggregate_failures do
    expect(page).to have_css("#announcements[role=status]", exact_text: "")
    click_button "Share"

    expect(page).to have_css("#announcements", exact_text: "Link copied.")
    expect(page).to have_css("#announcements", exact_text: "", wait: 8)
  end

  it "says Share again after two clicks in a row" do
    click_button "Share"
    click_button "Share"
    page.evaluate_async_script("setTimeout(arguments[0], 2500)")

    expect(page).to have_share_button("Share")
  end

  context "with a touch screen" do
    before { touch_screen(true) }
    after { touch_screen(false) }

    def answer_the_menu_with(error) = page.execute_script("navigator.share = () => Promise.reject(new DOMException('', '#{error}'))")

    it "opens the phone's own menu, which can copy the address too", :aggregate_failures do
      page.execute_script("navigator.share = (shared) => { window.shared = shared; return Promise.resolve() }")
      click_button "Share"

      expect(page.evaluate_script("window.shared")).to eq("title" => page.title, "url" => page.current_url)
      expect(page).to have_no_css(".share-button", exact_text: "Copied!")
    end

    it "copies nothing once that menu is closed without a choice" do
      answer_the_menu_with("AbortError")
      click_button "Share"

      expect(page).to have_no_css(".share-button", exact_text: "Copied!")
    end

    it "copies the address if the phone refuses to open its menu" do
      answer_the_menu_with("NotAllowedError")
      click_button "Share"

      expect(page).to have_share_button("Copied!")
    end
  end

  it "says Share again on the way back to a page left right after a click" do
    click_button "Share"
    expect(page).to have_share_button("Copied!")
    find(".navbar-logo").click
    expect(page).to have_no_css(".share-button", exact_text: "Copied!")
    page.go_back

    expect(page).to have_share_button("Share")
  end

  it "has screen readers say it again on the way back to that page", :aggregate_failures do
    click_button "Share"
    expect(page).to have_css("#announcements", exact_text: "Link copied.")
    find(".navbar-logo").click
    expect(page).to have_no_css(".share-button")
    page.go_back
    expect(page).to have_share_button("Share")
    expect(page).to have_css("#announcements", exact_text: page.title)
    click_button "Share"

    expect(page).to have_css("#announcements", exact_text: "Link copied.")
  end

  it "leaves nothing to read in the copy that the browser itself keeps of a page", :aggregate_failures do
    click_button "Share"
    expect(page).to have_css("#announcements", exact_text: "Link copied.")
    page.execute_script("dispatchEvent(new PageTransitionEvent('pagehide', { persisted: true }))")

    expect(page).to have_css("#announcements", exact_text: "", wait: 0)
  end

  it "says Share again on the way back to the dates of an instrument page changed right after a click" do
    seed_asset_values(create(:stock, symbol: "NKE"), [2.days.ago.to_date, 1.day.ago.to_date]) { { close: 50.0 } }
    visit instrument_path("NKE")
    open_chart_settings
    click_button "Share"
    expect(page).to have_share_button("Copied!")
    page.execute_script("addEventListener('turbo:load', () => { document.documentElement.dataset.loaded = '' })")
    click_button "Apply"
    expect(page).to have_css("html[data-loaded]")
    page.go_back
    expect(page).to have_current_path(instrument_path("NKE"))

    expect(page).to have_share_button("Share")
  end
end
