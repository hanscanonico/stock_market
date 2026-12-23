# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset pickers on a page Back returns to", :js do
  before do
    accept_cookie_consent
    dates = [3.days.ago.to_date, 2.days.ago.to_date, 1.day.ago.to_date]
    { "AAPL" => "Apple Inc.", "MSFT" => "Microsoft Corp." }.each do |symbol, name|
      seed_asset_values(create(:stock, symbol: symbol, name: name), dates) { { close: 100.0 } }
    end
  end

  def pick(name, from:)
    find("##{from} + .ts-wrapper .ts-control").click
    find("##{from} + .ts-wrapper .option", text: name).click
  end

  # The address changes before the page does.
  def wait_for_turbo
    page.execute_script(<<~JS)
      delete document.documentElement.dataset.loaded
      addEventListener("turbo:load", () => { document.documentElement.dataset.loaded = "" }, { once: true })
    JS
    yield
    expect(page).to have_css("html[data-loaded]")
  end

  def leave_and_come_back
    within(".footer-nav") { click_link I18n.t("footer.support") }
    expect(page).to have_no_css(".ts-wrapper")
    page.go_back
  end

  it "keeps the simulator's picker working after Calculate", :aggregate_failures do
    visit investment_simulations_path
    pick("Microsoft Corp.", from: "asset_symbol")
    wait_for_turbo { click_button "Calculate" }
    expect(page).to have_current_path(/asset_symbol=MSFT/)
    wait_for_turbo { page.go_back }
    expect(page).to have_current_path(investment_simulations_path)

    expect(page).to have_css("#asset_symbol + .ts-wrapper:not(.ts-hidden-accessible) .item", text: "Microsoft Corp.")
    expect(page).to have_css(".ts-wrapper", count: 2)
    expect(page).to have_css("#asset_symbol + .ts-wrapper input[tabindex='0']", visible: :all)
    pick("Apple Inc.", from: "asset_symbol")
    expect(find_by_id("asset_symbol", visible: :all).value).to eq("AAPL")
  end

  it "keeps an instrument picked from the list loaded on focus" do
    visit instrument_path("AAPL")
    pick("Microsoft Corp.", from: "compare_with")
    leave_and_come_back

    expect(page).to have_css("#compare_with + .ts-wrapper .item", text: "Microsoft Corp.")
    expect(find_by_id("compare_with", visible: :all).value).to eq("MSFT")
  end

  it "keeps a comparison cleared", :aggregate_failures do
    visit instrument_path("AAPL", compare_with: "MSFT")
    expect(page).to have_css("#compare_with + .ts-wrapper .item", text: "Microsoft Corp.")
    focus_and_clear
    leave_and_come_back

    expect(page).to have_css("#compare_with + .ts-wrapper .item", text: "None")
    expect(page).to have_css("#compare_with option[value='']", count: 1, visible: :all)
  end

  it "keeps a list of several without the instrument taken off it", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit new_arena_backtest_path(template: "golden_cross", config: { symbols: %w[AAPL MSFT] })
    within("#config_symbols + .ts-wrapper .item[data-value='AAPL']") { find(".remove").click }
    leave_and_come_back

    expect(page).to have_css("#config_symbols + .ts-wrapper .item", text: "MSFT")
    expect(page).to have_no_css("#config_symbols + .ts-wrapper .item", text: "AAPL")
  end

  # A comparison page scrolls itself to its results, which can move an option from under a click.
  def focus_and_clear
    page.execute_script("document.getElementById('compare_with-ts-control').focus()")
    expect(page).to have_css(".ts-dropdown .option", text: "Microsoft Corp.")
    find_by_id("compare_with-ts-control").send_keys("None")
    expect(page).to have_css(".ts-dropdown .option.active", text: "None")
    find_by_id("compare_with-ts-control").send_keys(:enter)
    expect(page).to have_css("#compare_with + .ts-wrapper .item", text: "None")
  end
end
