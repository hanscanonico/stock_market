# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — the form of a test", :js do
  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    { "AAPL" => "Apple Inc.", "KO" => "The Coca-Cola Company" }.each do |symbol, name|
      create(:stock, symbol: symbol, name: name, asset_values_count: 2)
    end
    create(:arena_backtest, :example, example_key: "dip_in_uptrend", example_symbol: "AAPL")
    create(:arena_stock_result, example_key: "dip_in_uptrend", example_symbol: "KO")
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def choose_asset(symbol)
    find_by_id("config_symbols-ts-control").send_keys(symbol)
    find(".ts-dropdown .option", text: "#{symbol} (").click
  end

  def remove_asset(symbol) = find(".ts-control .item[data-value='#{symbol}'] .remove").click
  def assets_sent = page.evaluate_script("new FormData(document.querySelector('form:has(.arena-strategy-group)')).getAll('config[symbols][]')")
  def example = find_by_id("test_examples")

  def write(value, name)
    fill_in name, with: value
    find_field(name).send_keys(:tab)
  end

  it "shows what the example gave on the stock that a visitor writes, and says it aloud", :aggregate_failures do
    visit new_arena_backtest_path
    expect(page).to have_text("Buy Apple after a sharp drop in a long rise.").and have_text("$100,000 became $112,000")

    choose_asset "KO"
    expect(page).to have_text("Buy an asset after a sharp drop in a long rise.").and have_no_text("$100,000 became")
    expect(page).to have_text("No result yet: run the test to see it.")

    remove_asset "AAPL"
    expect(page).to have_text("Buy KO after a sharp drop in a long rise.").and have_text("$100,000 became $150,000")
    expect(page).to have_css("[role=status]", text: "Buy KO after a sharp drop in a long rise.", visible: :all)
    expect(page).to have_current_path(new_arena_backtest_path)

    click_link "Golden cross"
    expect(page).to have_text("Own KO only while the 50-day average price is above the 200-day average.")
    expect(page).to have_css(".ts-control .item", text: "KO (The Coca-Cola Company)")
  end

  it "stops speaking of the example once the visitor writes something else", :aggregate_failures do
    visit new_arena_backtest_path
    expect(example).to have_css("[aria-current]", text: "Buy the dip").and have_text("$100,000 became $112,000")

    write "20", "config[buy][1][period]"
    expect(example).to have_no_css("[aria-current]").and have_no_text("Buy Apple")
    expect(example).to have_text("No result yet: run the test to see it.")
    expect(page).to have_css("[role=status]", text: "No result yet", visible: :all)

    write "14", "config[buy][1][period]"
    expect(example).to have_css("[aria-current]", text: "Buy the dip").and have_text("$100,000 became $112,000")

    find("summary", text: "Add a stop-loss").click
    write "10", "config[stop_loss]"
    expect(example).to have_text("Buy Apple after a sharp drop").and have_text("No result yet: run the test to see it.")
    expect(example).to have_css("a[href*='stop_loss%5D=10']", text: "Golden cross")
  end

  it "stops speaking of a known mix once its shares change", :aggregate_failures do
    mix = Arena::Classic.find("sixty_forty")
    mix.symbols.each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
    create(:arena_backtest, :example, **mix.key, strategy_key: mix.strategy_key, config: mix.full_config)
    visit new_arena_backtest_path(mix.form_params)
    expect(example).to have_css("[aria-current]", text: "60/40 portfolio").and have_text("$100,000 became $112,000")

    write "50", "config[mix][0][percent]"
    expect(example).to have_no_css("[aria-current]").and have_text("No result yet: run the test to see it.")
  end

  it "asks which assets only to a visitor who chooses them, on the way back too", :aggregate_failures do
    visit new_arena_backtest_path
    expect(page).to have_css(".ts-control .item", text: "AAPL (Apple Inc.)")

    select "Crypto", from: "What to trade"
    expect(page).to have_no_css("#config_symbols + .ts-wrapper").and have_text("Buy an asset after a sharp drop in a long rise.")
    expect(assets_sent).to be_empty

    click_link "← All tested strategies"
    expect(page).to have_css("h1", text: "Do popular trading strategies beat the market?")
    page.go_back
    expect(page).to have_select("What to trade", selected: "Crypto").and have_no_css("#config_symbols + .ts-wrapper")

    select "Assets I choose", from: "What to trade"
    expect(page).to have_css(".ts-control .item", text: "AAPL (Apple Inc.)")
    expect(assets_sent).to eq(["AAPL"])
  end

  it "points at the assets left out", :aggregate_failures do
    visit new_arena_backtest_path
    remove_asset "AAPL"
    expect(example).to have_text("Buy an asset after a sharp drop").and have_no_text("Apple")
    click_button "Run the test"

    expect(page).to have_current_path(new_arena_backtest_path)
    expect(page.evaluate_script("document.querySelector('#config_symbols').validity.valueMissing")).to be(true)
  end

  it "fits a narrow phone in French, whose words are the longest", :aggregate_failures do
    emulate_width(320)
    [{}, { strategy_key: "fixed_mix" }, { strategy_key: "rotation" }].each do |asked|
      visit new_arena_backtest_path(locale: :fr, **asked)
      find("summary", text: "Plus d'exemples").click

      expect(page).to have_button("Lancer le test")
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
    end
  end
end
