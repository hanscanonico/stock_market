# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset pickers on a page Back returns to", :js do
  before do
    accept_cookie_consent
    dates = [3.days.ago.to_date, 2.days.ago.to_date, 1.day.ago.to_date]
    { "AAPL" => "Apple Inc.", "KO" => "Coca-Cola", "MSFT" => "Microsoft Corp." }.each do |symbol, name|
      seed_asset_values(create(:stock, symbol: symbol, name: name), dates) { { close: 100.0 } }
    end
  end

  def pick(name, from:)
    find("##{from} + .ts-wrapper .ts-control").click
    find("##{from} + .ts-wrapper .option", text: name).click
  end

  def leave_and_come_back
    wait_for_turbo { within(".footer-nav") { click_link I18n.t("footer.support") } }
    wait_for_turbo { page.go_back }
  end

  it "names the asset of the simulation on the page, and still takes another", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: 3.days.ago.to_date)
    pick("Microsoft Corp.", from: "asset_symbol")
    wait_for_turbo { click_button "Calculate" }
    expect(page).to have_current_path(/asset_symbol=MSFT/)
    wait_for_turbo { page.go_back }

    expect(page).to have_css("#asset_symbol + .ts-wrapper:not(.ts-hidden-accessible) .item", text: "Apple Inc.")
    expect(page).to have_css(".ts-wrapper", count: 2)
    expect(page).to have_css("#asset_symbol + .ts-wrapper input[tabindex='0']", visible: :all)
    pick("Microsoft Corp.", from: "asset_symbol")
    expect(find_by_id("asset_symbol", visible: :all).value).to eq("MSFT")
  end

  it "keeps an asset picked but never sent" do
    visit investment_simulations_path
    pick("Microsoft Corp.", from: "asset_symbol")
    leave_and_come_back

    expect(page).to have_css("#asset_symbol + .ts-wrapper .item", text: "Microsoft Corp.")
  end

  it "names the instrument that the chart is compared with, if any", :aggregate_failures do
    visit instrument_path("AAPL")
    open_chart_settings
    wait_for_turbo { pick("Microsoft Corp.", from: "compare_with") }
    leave_and_come_back
    open_chart_settings
    expect(page).to have_css("#compare_with + .ts-wrapper .item", text: "Microsoft Corp.")
    expect(page).to have_css("#compare_with option[value='']", count: 1, visible: :all)

    wait_for_turbo { page.go_back }
    expect(page).to have_css(".chart-container .panel-title", text: "Price chart")
    expect(page).to have_css("#compare_with + .ts-wrapper .item", text: "None")
    expect(find_by_id("compare_with", visible: :all).value).to eq("")
  end

  it "keeps a list of several without the instrument taken off it", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit new_arena_backtest_path(template: "golden_cross", config: { symbols: %w[AAPL KO MSFT] })
    within("#config_symbols + .ts-wrapper .item[data-value='KO']") { find(".remove").click }
    leave_and_come_back

    expect(page).to have_css("#config_symbols + .ts-wrapper .item", text: "MSFT")
    expect(page).to have_no_css("#config_symbols + .ts-wrapper .item", text: "KO")
  end
end
