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

  def visit_compared
    visit instrument_path(symbol: stock.symbol, compare_with: microsoft.symbol)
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

  it "is a button away from the title of the chart, and compares at once", :aggregate_failures do
    visit instrument_path(symbol: stock.symbol)
    click_button "Compare"
    expect(page).to have_css("#compare_with-ts-control:focus")

    type_in_select("micro")
    expect(page).to have_css(".ts-dropdown .option.active", text: "Microsoft Corp.")
    wait_for_turbo { type_in_select(:enter) }

    expect(page).to have_current_path(/compare_with=MSFT/)
    expect(page).to have_css(".chart-container .panel-title", text: "AAPL vs MSFT")
    expect(page).to have_css(".chart-settings:not([open])")
    expect(page).to have_css(".chart-actions a:focus", text: "MSFT")
  end

  it "stops the comparison as None is picked", :aggregate_failures do
    visit_compared
    expect(page).to have_no_button("Compare")
    clear_with_the_keyboard

    expect(page).to have_button("Compare")
    expect(page).to have_css(".chart-container .panel-title", text: "Price chart")
  end

  context "with prices that can be shown in euros and pounds too" do
    before do
      %w[EUR GBP].each do |base|
        pair = create(:foreign_exchange, base_currency: base, quote_currency: "USD")
        seed_asset_values(pair, (1..3).map { |days| days.days.ago.to_date }) { { close: 2.0 } }
      end
    end

    let(:currencies) { ["€ EUR", "£ GBP", "$ USD"] }

    it "compares in the currency of each", :aggregate_failures do
      visit instrument_path(symbol: stock.symbol, display_currency: "GBP")
      expect(page).to have_select("Currency", options: currencies, selected: "£ GBP")
      open_select
      find(".ts-dropdown .option", text: "Microsoft Corp.").click
      expect(page).to have_css(".chart-container .panel-title", text: "AAPL vs MSFT")
      open_chart_settings

      expect(page).to have_select("Currency", options: ["— (native currencies)", *currencies], selected: "— (native currencies)")
    end

    it "goes back to the instrument's own currency once the comparison is cleared" do
      visit_compared
      clear_with_the_keyboard
      open_chart_settings

      expect(page).to have_select("Currency", options: currencies, selected: "$ USD")
    end

    it "stays in the currency of a comparison once it is cleared" do
      visit instrument_path(symbol: stock.symbol, compare_with: microsoft.symbol, comparison_mode: "1", display_currency: "GBP")
      clear_with_the_keyboard

      expect(page).to have_select("Currency", options: currencies, selected: "£ GBP")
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
      visit_compared
      expect(page).to have_select("Currency", options: ["— (native currencies)", "Fr CHF", "£ GBP"])

      clear_with_the_keyboard
      open_chart_settings

      expect(page).to have_select("Currency", selected: "$ USD")
    end
  end

  it "keeps the active comparison selected once the list has loaded", :aggregate_failures do
    visit_compared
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
end
