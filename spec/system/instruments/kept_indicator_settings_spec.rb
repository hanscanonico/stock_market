# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator settings a member changes", :js do
  let(:user) { create(:user, confirmed_at: Time.current) }
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  let(:cloud) { ["Tenkan", "Kijun", "Senkou A", "Senkou B", "Chikou"].map { |line| "Ichimoku #{line}" } }

  before do
    seed_asset_values(stock, (1..90).map { |days| days.days.ago.to_date }.reverse) { |_, i| { close: 100.0 + i } }
    user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: [
      { "kind" => "ichimoku", "position" => 0, "params" => { "tenkan" => "9", "kijun" => "26", "senkou_b" => "52" } },
      { "kind" => "sma", "position" => 1, "params" => { "periods" => [20] } }
    ])
    accept_cookie_consent
    login_as(user, scope: :user)
  end

  it "are still there on the next visit", :aggregate_failures do
    visit instrument_path("AAPL")
    fill_in "ichimoku_params[tenkan]", with: "12\t"
    find(".indicator-chip", text: "SMA 50").click
    expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20", "SMA 50", *cloud)

    visit instrument_path("AAPL")
    expect(page).to have_field("ichimoku_params[tenkan]", with: "12")
    expect(page).to have_css(".indicator-chip:has(:checked)", text: "SMA 20")
    expect(page).to have_css(".indicator-chip:has(:checked)", text: "SMA 50")
  end

  # Chrome keeps a page in memory, settings included, unless a request is still running as one leaves it.
  it "are still there after leaving at once, then coming back with the browser's buttons", :aggregate_failures do
    visit instruments_path
    visit instrument_path("AAPL")
    fill_in "ichimoku_params[tenkan]", with: "12\t"
    page.go_back
    expect(page).to have_css("h1", text: "Assets")
    page.server.wait_for_pending_requests
    page.go_forward

    expect(page).to have_css("#indicator_ichimoku[src*='tenkan%5D=12']")
    expect(page).to have_field("ichimoku_params[tenkan]", with: "12")
  end

  context "with a session that ended while the page was open" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "are drawn all the same", :aggregate_failures do
      visit instrument_path("AAPL")
      expect(page).to have_field("ichimoku_params[tenkan]", with: "9")
      logout(:user)
      page.driver.browser.manage.delete_all_cookies
      fill_in "ichimoku_params[tenkan]", with: "12\t"

      expect(page).to have_css("#indicator_ichimoku[src*='tenkan%5D=12']")
      expect(page).to have_field("ichimoku_params[tenkan]", with: "12")
    end
  end
end
