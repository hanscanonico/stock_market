# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Back after a part of the page changed the address", :js do
  let(:days) { (0..60).map { |day| Date.new(2024, 3, 1) + day } }

  before do
    driven_by(:selenium_chrome_headless)
    [create(:stock, symbol: "AAPL"), create(:etf, symbol: "SPY"), create(:crypto, symbol: "BTC-USD")].each do |asset|
      seed_asset_values(asset, days) { |_date, i| { close: 100.0 + i } }
    end
  end

  def choose_category(category)
    wait_for_turbo { find("a[href$='category=#{category}']", match: :first).click }
  end

  def go_back = wait_for_turbo { page.go_back }

  def symbols = all(".instrument-name").map(&:text)

  it "shows the whole list again after two categories", :aggregate_failures do
    visit instruments_path
    choose_category("crypto")
    choose_category("etf")

    go_back
    expect(page).to have_current_path(instruments_path(category: "crypto"))
    expect(symbols).to contain_exactly(a_string_including("BTC-USD"))
    go_back
    expect(page).to have_current_path(instruments_path)
    expect(symbols.size).to eq(3)
  end

  it "shows the whole list again after a category and one of its instruments", :aggregate_failures do
    visit instruments_path
    choose_category("crypto")
    wait_for_turbo { find(".instrument-name .row-link").click }

    go_back
    expect(symbols).to contain_exactly(a_string_including("BTC-USD"))
    go_back
    expect(symbols.size).to eq(3)
  end

  it "brings a page back as it was left after an indicator drew itself", :aggregate_failures do
    user = create(:user)
    user.chart_preferences.create!(asset: Asset.find_by_symbol("AAPL"), enabled_indicators: [{ kind: "sma", position: 0, params: { periods: [20] } }])
    login_as(user, scope: :user)
    visit instrument_path("AAPL")
    expect(page).to have_css("#indicator_sma .indicator-chip")
    page.execute_script("document.querySelector('h1').dataset.left = ''")
    wait_for_turbo { within(".footer-nav") { click_link I18n.t("footer.support") } }

    go_back
    expect(page).to have_css("h1[data-left]")
  end

  it "charts each period at its own address, over the dates that it covers", :aggregate_failures do
    visit instrument_path("AAPL")
    open_chart_settings
    %w[2024-03-10 2024-03-20].each do |date|
      page.execute_script("document.querySelector('[name=start_date]').value = '#{date}'")
      wait_for_turbo { click_button I18n.t("assets.show.date_filter.apply") }
    end

    go_back
    expect(page).to have_css("[data-stock-chart-data-value*='[\"2024-03-10\"']")
    expect(page).to have_field("start_date", with: "2024-03-10")
    go_back
    expect(page).to have_css("[data-stock-chart-data-value*='[\"2024-03-01\"']")
    expect(page).to have_field("start_date", with: "")
  end

  it "shows each period of the Arena at its own address", :aggregate_failures do
    visit alpha_arena_path
    ["2 months", "1 year"].each { |period| wait_for_turbo { click_link period, exact: true } }
    expect(page).to have_current_path(alpha_arena_path(horizon: "year"))

    { "2 months" => alpha_arena_path(horizon: "two_months"), "1 week" => alpha_arena_path }.each do |period, address|
      go_back
      expect(page).to have_current_path(address)
      expect(page).to have_css(".tab-link[aria-current]", exact_text: period)
    end
  end

  it "shows the results of each amount at its own address, under the form that asked for them", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")
    [250, 700].each do |amount|
      fill_in "amount", with: amount
      wait_for_turbo { click_button "Calculate" }
    end

    { "250" => "$500", "100" => "$200" }.each do |amount, invested|
      go_back
      expect(page).to have_css(".simulation-gain", text: "on #{invested} invested")
      expect(page).to have_field("amount", with: amount)
    end
  end

  it "keeps what was typed and never sent, even in a form that an answer had replaced", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")
    fill_in "amount", with: 250
    wait_for_turbo { click_button "Calculate" }
    go_back
    fill_in "amount", with: 300
    wait_for_turbo { within(".footer-nav") { click_link I18n.t("footer.support") } }

    go_back
    expect(page).to have_field("amount", with: "300")
  end
end
