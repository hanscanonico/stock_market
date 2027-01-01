# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — a rule that reads another instrument", :js do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:dates) { (Date.new(2024, 10, 1)..Date.new(2025, 3, 28)).select(&:on_weekday?) }

  before do
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
    accept_cookie_consent
    seed_asset_values(create(:etf, symbol: "SPY", name: "SPDR S&P 500 ETF"), dates) { |_date, i| { open: 400 + i, close: 400 + i } }
    vix = create(:asset, symbol: "^VIX", name: "CBOE Volatility Index", currency: "USD", assetable: build(:assets_index))
    seed_asset_values(vix, dates) { |_date, i| { open: 10 + (i % 30), close: 10 + (i % 30) } }
  end

  after { clear_emulated_width }

  def picker(rule = 0) = find("#config_buy_#{rule}_watch + .ts-wrapper")

  def watch(symbol, rule: 0)
    picker(rule).find(".ts-control").click
    find_by_id("config_buy_#{rule}_watch-ts-control").send_keys(symbol)
    find(".ts-dropdown .option", text: "(#{symbol})").click
  end

  def price_above(number, rule: 0)
    select "Price (close)", from: "config[buy][#{rule}][indicator_kind]"
    select "A number", from: "config[buy][#{rule}][compare_kind]"
    fill_in "config[buy][#{rule}][threshold]", with: number
  end

  it "reads the asset traded unless another is picked, and tests the S&P 500 fund on the VIX", :aggregate_failures do
    visit instrument_path("SPY")
    click_link "Test a strategy on it"
    expect(picker).to have_css(".item", text: "This asset")

    watch "^VIX"
    price_above 30
    fill_in I18n.t("arena.backtests.form.starts_on"), with: Date.new(2025, 1, 6)
    fill_in I18n.t("arena.backtests.form.ends_on"), with: Date.new(2025, 3, 28)
    click_button I18n.t("arena.backtests.form.submit")

    expect(page).to have_text("Buys when the VIX is above 30")
    expect(user.arena_backtests.last.config["buy"].first).to include("watch" => "^VIX", "threshold" => 30.0)
  end

  it "refuses a number the instrument never came near, in its own unit" do
    visit instrument_path("SPY")
    click_link "Test a strategy on it"
    watch "^VIX"
    price_above 3000
    click_button I18n.t("arena.backtests.form.submit")

    expect(page).to have_text("3,000").and have_text("the VIX")
  end

  it "fits a narrow phone in French with an instrument picked" do
    emulate_width(320)
    visit new_arena_backtest_path(locale: :fr, template: "buy_on_fear")

    expect(picker).to have_css(".item", text: "^VIX")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
  end
end
