# frozen_string_literal: true

require "rails_helper"

RSpec.describe "New alert on a slow connection", :js do
  let!(:stock) { create(:stock, symbol: "AAPL") }

  before do
    login_as(create(:user), scope: :user)
    visit root_path
    block_requests("*asset_options*")
    visit new_indicator_alert_path(asset_id: stock.id)
  end

  # Selenium reuses one browser across examples, so the blocked address must not leak.
  after { block_requests }

  def block_requests(*urls)
    page.driver.browser.execute_cdp("Network.enable")
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: urls)
  end

  def save_alert
    select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
    fill_in "indicator_alert[period]", with: "50"
    select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
    fill_in "indicator_alert[threshold]", with: "30"
    click_button I18n.t("alerts.form.save")
    expect(page).to have_current_path(indicator_alerts_path)
  end

  it "saves the chosen asset before the list of assets arrives", :aggregate_failures do
    expect(page).to have_no_field("indicator_alert[asset_id]", type: "select")
    save_alert

    expect(IndicatorAlert.sole.asset).to eq(stock)
  end

  it "saves the asset picked in the list once it has arrived" do
    other = create(:stock, symbol: "MSFT")
    block_requests
    visit new_indicator_alert_path(asset_id: stock.id)
    find(".ts-control", text: "AAPL").click
    find(".ts-dropdown .option", text: "MSFT").click
    save_alert

    expect(IndicatorAlert.sole.asset).to eq(other)
  end

  it "keeps the chosen asset through a change of category made before the list arrives" do
    block_requests
    click_button I18n.t("categories.stock")

    expect(page).to have_css(".ts-control", text: "AAPL")
  end
end
