# frozen_string_literal: true

require "rails_helper"

RSpec.describe "New alert on a slow connection", :js do
  let!(:stock) { create(:stock, symbol: "AAPL") }

  before { login_as(create(:user), scope: :user) }

  # Selenium reuses one browser across examples, so the blocked address must not leak.
  after { block_requests }

  def block_requests(*urls)
    page.driver.browser.execute_cdp("Network.enable")
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: urls)
  end

  it "keeps the chosen asset while the list of assets hasn't arrived", :aggregate_failures do
    visit root_path
    block_requests("*asset_options*")
    visit new_indicator_alert_path(asset_id: stock.id)
    find(".ts-control", text: "AAPL").click
    expect(page).to have_css(".ts-dropdown .option", count: 1)

    fill_in "Value", with: "25"
    click_button "Save alert"
    expect(page).to have_current_path(indicator_alerts_path)
    expect(IndicatorAlert.sole).to have_attributes(asset: stock, threshold: 25)
  end
end
