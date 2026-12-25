# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instrument comparison select", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let!(:microsoft) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }
  let!(:bitcoin) { create(:crypto, symbol: "BTC", name: "Bitcoin") }

  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent

    [stock, microsoft].product([3, 2, 1]).each do |asset, days|
      create(:stock_value, asset: asset, date: days.days.ago.to_date, close: 100.0 + days)
    end
  end

  # Selenium reuses one browser across examples, so blocked URLs would leak into later specs.
  after { page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: []) }

  def options_requests
    page.evaluate_script(<<~JS)
      performance.getEntriesByType("resource").filter((r) => r.name.includes("asset_options")).length
    JS
  end

  def visit_with_settings_open
    visit instrument_path(symbol: stock.symbol)
    open_chart_settings
  end

  def open_select = find(".ts-control").click

  def focus_select
    page.execute_script("document.getElementById('compare_with-ts-control').focus()")
  end

  def type_in_select(*keys) = find_by_id("compare_with-ts-control").send_keys(*keys)

  # A comparison page scrolls itself to its chart, which can move an option from under a click.
  def clear_with_the_keyboard
    focus_select
    expect(page).to have_css(".ts-dropdown .option", text: "Bitcoin")
    type_in_select("None")
    expect(page).to have_css(".ts-dropdown .option.active", text: "None")
    type_in_select(:enter)
  end

  it "fetches the options once, on focus, and searches them", :aggregate_failures do
    visit_with_settings_open

    expect(page).to have_css(".ts-wrapper")
    expect(options_requests).to eq(0)

    open_select
    expect(page).to have_css(".ts-dropdown .option", text: "Microsoft Corp.")
    expect(page).to have_css(".ts-dropdown .option", text: "Bitcoin")

    type_in_select("bitc")
    expect(page).to have_css(".ts-dropdown .option", text: "Bitcoin")
    expect(page).to have_no_css(".ts-dropdown .option", text: "Microsoft Corp.")

    type_in_select("zzz")
    expect(page).to have_css(".ts-dropdown .no-results")

    expect(options_requests).to eq(1)
  end

  it "finds an asset of the loaded list by its nickname" do
    create(:stock, symbol: "META", name: "Meta Platforms Inc.")
    visit_with_settings_open
    open_select
    type_in_select("facebook")

    expect(page).to have_css(".ts-dropdown .option", count: 1, text: "META (Meta Platforms Inc.)")
  end

  it "compares against the option picked from the loaded list", :aggregate_failures do
    visit_with_settings_open

    open_select
    find(".ts-dropdown .option", text: "Microsoft Corp.").click
    click_button "Apply"

    expect(page).to have_css(".panel-title", text: "AAPL vs MSFT")
    expect(page).to have_css(".ts-control .item", text: "Microsoft Corp.")
  end

  context "with prices that can be shown in euros and pounds too" do
    before do
      %w[EUR GBP].each do |base|
        pair = create(:foreign_exchange, base_currency: base, quote_currency: "USD")
        seed_asset_values(pair, (1..3).map { |days| days.days.ago.to_date }) { { close: 2.0 } }
      end
    end

    def choose_and_clear_a_comparison
      open_select
      find(".ts-dropdown .option", text: "Microsoft Corp.").click
      expect(page).to have_select("Display in:", selected: "— (native currencies)")

      open_select
      find(".ts-dropdown .option", text: "None").click
    end

    it "goes back to the instrument's own currency once the comparison is cleared" do
      visit_with_settings_open
      choose_and_clear_a_comparison

      expect(page).to have_select("Display in:", options: ["€ EUR", "£ GBP", "$ USD"], selected: "$ USD")
    end

    it "goes back to the currency the page is shown in" do
      visit instrument_path(symbol: stock.symbol, display_currency: "GBP")
      choose_and_clear_a_comparison

      expect(page).to have_select("Display in:", options: ["€ EUR", "£ GBP", "$ USD"], selected: "£ GBP")
    end

    it "goes back to the currency the page is shown in once a category leaves the comparison out" do
      visit instrument_path(symbol: stock.symbol, display_currency: "GBP")
      open_select
      find(".ts-dropdown .option", text: "Microsoft Corp.").click
      expect(page).to have_select("Display in:", selected: "— (native currencies)")
      click_button "Crypto"

      expect(page).to have_select("Display in:", options: ["€ EUR", "£ GBP", "$ USD"], selected: "£ GBP")
    end

    it "stays in the chosen currency once a category keeps the comparison", :aggregate_failures do
      visit instrument_path(symbol: stock.symbol, compare_with: microsoft.symbol, comparison_mode: "1", display_currency: "GBP")
      click_button "Stocks"

      expect(page).to have_css("#asset_comparison_select[src*='category=stock'][complete]")
      expect(page).to have_select("Display in:", selected: "£ GBP")
    end

    def clear_an_applied_comparison(**params)
      visit instrument_path(symbol: stock.symbol, compare_with: microsoft.symbol, **params)
      clear_with_the_keyboard
    end

    it "goes back to the instrument's own currency once an applied comparison is cleared" do
      clear_an_applied_comparison

      expect(page).to have_select("Display in:", options: ["€ EUR", "£ GBP", "$ USD"], selected: "$ USD")
    end

    it "stays in the currency of an applied comparison once it is cleared" do
      clear_an_applied_comparison(comparison_mode: "1", display_currency: "GBP")

      expect(page).to have_select("Display in:", options: ["€ EUR", "£ GBP", "$ USD"], selected: "£ GBP")
    end
  end

  context "with an applied comparison that shares only other currencies with the instrument" do
    before do
      microsoft.update!(currency: "EUR")
      %w[CHF GBP].product(%w[USD EUR]).each do |quote, base|
        pair = create(:foreign_exchange, base_currency: base, quote_currency: quote)
        seed_asset_values(pair, (1..3).map { |days| days.days.ago.to_date }) { { close: 2.0 } }
      end
    end

    it "shows the instrument in its own currency again once the comparison is cleared", :aggregate_failures do
      visit instrument_path(symbol: stock.symbol, compare_with: microsoft.symbol)
      expect(page).to have_select("Display in:", options: ["— (native currencies)", "Fr CHF", "£ GBP"])

      clear_with_the_keyboard
      find_button("Apply").send_keys(:enter)

      expect(page).to have_select("Display in:", selected: "$ USD")
    end
  end

  it "keeps the active comparison selected once the list has loaded", :aggregate_failures do
    visit instrument_path(symbol: stock.symbol, compare_with: microsoft.symbol)

    expect(page).to have_css(".ts-control .item", text: "Microsoft Corp.")

    # A comparison page scrolls itself to its chart, which can move the control from under a click.
    focus_select
    expect(page).to have_css(".ts-dropdown .option", text: "Bitcoin")
    expect(page).to have_css(".ts-dropdown .option.active", text: "Microsoft Corp.")
    type_in_select(:escape)
    expect(page).to have_css(".ts-control .item", text: "Microsoft Corp.")
  end

  it "fetches the list again on the next focus after a failed load", :aggregate_failures do
    visit_with_settings_open
    page.driver.browser.execute_cdp("Network.enable")
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: ["*asset_options*"])

    open_select
    expect(page).to have_no_css(".ts-wrapper.loading")
    expect(page).to have_no_css(".ts-dropdown .option", text: "Bitcoin")

    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: [])
    find("h1").click
    open_select

    expect(page).to have_css(".ts-dropdown .option", text: "Bitcoin")
  end

  it "fetches the options on keyboard focus" do
    visit_with_settings_open
    expect(page).to have_css(".ts-wrapper")

    focus_select

    expect(page).to have_css(".ts-dropdown .option", text: "Bitcoin")
  end

  it "narrows an opened list with the category pills", :aggregate_failures do
    visit_with_settings_open

    open_select
    expect(page).to have_css(".ts-dropdown .option", text: "Microsoft Corp.")
    find("h1").click

    click_button "Crypto"
    expect(page).to have_css("select[name=compare_with] option", text: "Bitcoin", visible: :all)
    open_select
    expect(page).to have_css(".ts-dropdown .option", text: "Bitcoin")
    expect(page).to have_no_css(".ts-dropdown .option", text: "Microsoft Corp.")
  end
end
