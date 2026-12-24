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

  it "are set by typing a price, listed with the current one, paused and deleted", :aggregate_failures do
    visit indicator_alerts_path
    click_link "New price alert"
    expect(page).to have_css("h1", text: "New price alert")
    visit new_price_alert_path(asset_id: apple.id)
    expect(page).to have_text("Apple Inc. is at $345.50.")

    fill_in "Price to reach", with: "350"
    click_button I18n.t("alerts.form.save")
    expect(page).to have_text("We'll email you when Apple Inc. rises to $350.00.")
    expect(rows.sole).to have_text("rises to $350.00").and have_text("$345.50").and have_text("Live")

    within("#price-alerts") { click_button "Pause" }
    expect(page).to have_css("#price-alerts .badge", text: "PAUSED")
    within("#price-alerts") { accept_confirm { click_button "Delete" } }
    expect(page).to have_no_css("#price-alerts .alert-row")
  end

  it "keep one that went off, with its price, and fit a 320 px phone in French", :aggregate_failures do
    create(:price_alert, user: user, asset: apple, price: 344, active: false, reached_price: 344.2,
                         reached_on: Date.new(2026, 12, 23), reached_at: Time.utc(2026, 12, 23, 16), reached_zone: "America/New_York")
    create(:price_alert, user: user, asset: apple, price: 350)
    user.update!(locale: "fr")
    emulate_width(320)
    visit indicator_alerts_path

    expect(rows.last).to have_text("Monté à 344,20").or have_text("Monté à $344")
    expect(rows.last).to have_no_button("Réactiver")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320

    visit new_price_alert_path(asset_id: apple.id)
    expect(page).to have_field("Prix à atteindre")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
  end
end
