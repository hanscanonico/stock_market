# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Price alerts", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:user) { create(:user, :pro) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(apple, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_date, i| { close: 340 + i } }
    apple.refresh_price_cache!
    publish(live_quote("AAPL", price: 345.5, previous_close: 341.0))
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  after { clear_emulated_width }

  def rows = all("#price-alerts .alert-row")

  # So that the page can't refresh its rows before the click.
  def block_requests(*urls)
    page.driver.browser.execute_cdp("Network.enable")
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: urls)
  end

  def come_back_to_the_page = page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

  it "are set by typing a price, listed with the current one, changed, paused and deleted", :aggregate_failures do
    visit indicator_alerts_path
    click_link "New price alert"
    find(".ts-control").click
    find(".ts-dropdown .option", text: "Apple Inc.").click
    expect(page).to have_css("#price_alert_asset", text: "Apple Inc. $345.50 Live ▲ +1.32%", normalize_ws: true)

    publish(live_quote("AAPL", price: 346.2, previous_close: 341.0))
    come_back_to_the_page
    expect(page).to have_css("#price_alert_asset", text: "$346.20")

    fill_in "Price to reach", with: "350"
    click_button I18n.t("alerts.form.save")
    expect(page).to have_text("We'll email you when Apple Inc. rises to $350.00.")
    expect(rows.sole).to have_text("rises to $350.00").and have_text("$346.20").and have_text("Live")

    within("#price-alerts") { click_link "Change" }
    click_link "+5% $363.51"
    expect(page).to have_field("Price to reach", with: "363.51")
    click_button I18n.t("alerts.form.save")
    expect(page).to have_text("We'll email you when Apple Inc. rises to $363.51.")

    within("#price-alerts") { click_button "Pause" }
    expect(page).to have_css("#price-alerts .badge", text: "Paused")
    expect(rows.sole).to have_button("Resume").and have_no_button("Pause")
    within("#price-alerts") { accept_confirm { click_button "Delete" } }
    expect(page).to have_no_css("#price-alerts .alert-row")
  end

  it "suggest levels around the price, which fill in the field without leaving the form", :aggregate_failures do
    visit new_price_alert_path(asset_id: apple.id)
    expect(page).to have_css("#price_alert_asset a", count: 4).and have_link("+5% $362.78")
    publish(live_quote("AAPL", price: 346.2, previous_close: 341.0))
    come_back_to_the_page
    click_link "+5% $363.51"

    expect(page).to have_field("Price to reach", with: "363.51", focused: true)
    expect(page).to have_link("-10% $311.58")
    click_button I18n.t("alerts.form.save")
    expect(page).to have_text("We'll email you when Apple Inc. rises to $363.51.")
  end

  it "lead from one that went off to the next, on the same asset", :aggregate_failures do
    create(:price_alert, user: user, asset: apple, price: 344, active: false, reached_price: 344.2, reached_on: Date.new(2026, 12, 22))
    visit indicator_alerts_path
    click_link "Wait for another price"

    expect(page).to have_css(".ts-control", text: "AAPL")
    click_link "+5% $362.78"
    expect(page).to have_field("Price to reach", with: "362.78")
    click_button I18n.t("alerts.form.save")
    expect(page).to have_text("We'll email you when Apple Inc. rises to $362.78.")
  end

  it "show on an open page that one went off, once, so that the focus stays", :aggregate_failures do
    alert = create(:price_alert, user: user, asset: apple, price: 346, armed_at: 1.hour.ago)
    visit indicator_alerts_path
    expect(rows.sole).to have_text("rises to $346.00 (+0.14% to go)")
    within("#price-alerts") { find_button("Delete").execute_script("this.focus()") }

    newest = live_quote("AAPL", price: 347.0, previous_close: 341.0, at: 1.minute.from_now)
    publish(newest)
    expect(alert.claim!(LiveQuotes::InstrumentPrice.new(asset: apple, quote: newest))).to be_truthy
    come_back_to_the_page
    expect(page).to have_css("#price-alerts .badge", text: "Reached")
    expect(rows.sole).to have_text("Rose to $347.00").and have_no_text("to go")
    expect(page).to have_css("#price-alerts button:focus", text: "Delete")

    another = find_link("Wait for another price")
    another.execute_script("this.focus()")
    publish(live_quote("AAPL", price: 348.0, previous_close: 341.0, at: 2.minutes.from_now))
    come_back_to_the_page
    expect(rows.sole).to have_text("$348.00")
    expect(another).to match_css(":focus")
  end

  it "are followed by those on an indicator, whose row shows once that they went off", :aggregate_failures do
    alert = create(:indicator_alert, user: user, asset: apple, repeat: false)
    visit indicator_alerts_path
    expect(page).to have_css("#indicator-alerts .badge", text: "Active")
    find_button("Pause").execute_script("this.focus()")

    alert.claim_trigger!(Indicators::Answer.new(state: :holds, bar_date: Date.current, value: 72))
    come_back_to_the_page
    expect(page).to have_css("#indicator-alerts .badge", text: "Paused")
    expect(page).to have_css("#indicator-alerts .alert-row", text: "triggered less than a minute ago")

    expect(page).to have_css("#indicator-alerts button:focus", text: "Resume")
    publish(live_quote("AAPL", price: 348.0, previous_close: 341.0, at: 2.minutes.from_now))
    come_back_to_the_page
    expect(page).to have_css("#indicator-alerts .alert-row", text: "$348.00")
    expect(page).to have_css("#indicator-alerts button:focus", text: "Resume")
  end

  it "show that one went off, if it did before a click on Pause", :aggregate_failures do
    alert = create(:price_alert, user: user, asset: apple, price: 345, armed_at: 1.hour.ago)
    block_requests("*/live-alerts*")
    visit indicator_alerts_path
    expect(page).to have_css("#price-alerts .badge", text: "Active")
    expect(alert.claim!(LiveQuotes::InstrumentPrice.build(asset: apple))).to be_truthy
    within("#price-alerts") { click_button "Pause" }

    expect(page).to have_css("#price-alerts .badge", text: "Reached")
    expect(rows.sole).to have_text("Rose to $345.50").and have_no_button("Resume")
  ensure
    block_requests
  end

  it "don't move the field of a phone as the price of the asset comes", :aggregate_failures do
    emulate_width(390)
    visit new_price_alert_path
    expect(page).to have_css("#price_alert_asset", text: "Choose an asset to see its price.")
    top = page.evaluate_script("document.getElementById('price_alert_price').getBoundingClientRect().top + scrollY")

    find(".ts-control").click
    find(".ts-dropdown .option", text: "Apple Inc.").click
    expect(page).to have_css("#price_alert_asset", text: "$345.50").and have_link("+5% $362.78")
    expect(page.evaluate_script("document.getElementById('price_alert_price').getBoundingClientRect().top + scrollY")).to eq(top)
  end

  it "keep one that went off, with its price, and fit a 320 px phone in French", :aggregate_failures do
    create(:price_alert, user: user, asset: apple, price: 344, active: false, reached_price: 344.2, price_at_check: 343.5,
                         reached_on: Date.new(2026, 12, 23), reached_at: Time.utc(2026, 12, 23, 16), reached_zone: "America/New_York")
    create(:price_alert, user: user, asset: apple, price: 350)
    user.update!(locale: "fr")
    emulate_width(320)
    visit indicator_alerts_path

    expect(rows.last).to have_text(/En hausse à 344,20 \$, le plus haut du jour, vu le 23 décembre 2026, .*343,50 \$/)
    expect(rows.last).to have_no_button("Réactiver")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320

    visit new_price_alert_path(asset_id: apple.id)
    expect(page).to have_field("Prix à atteindre")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
  end
end
