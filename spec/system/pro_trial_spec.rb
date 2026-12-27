# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pro trial" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    driven_by(:rack_test)
    travel_to(Time.zone.local(2026, 12, 23, 17))
    seed_asset_values(apple, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_date, i| { close: 340 + i } }
    apple.refresh_price_cache!
    create(:price_alert, user: user, asset: apple, price: 400)
    login_as(user, scope: :user)
  end

  it "is started at a free limit, and the second alert is then saved", :aggregate_failures do
    visit new_price_alert_path(asset_id: apple.id)
    expect(page).to have_text("yours is in use")

    click_button "Try Pro free for 7 days, no card needed"

    expect(page).to have_current_path(new_price_alert_path(asset_id: apple.id))
    expect(page).to have_text("Your Pro trial has started. It ends on December 30, 2026, and nothing will be charged.")
    expect(page).to have_no_text("yours is in use")

    fill_in "Price to reach", with: "300"
    click_button I18n.t("alerts.form.save")

    expect(page).to have_text("We'll email you when Apple Inc. falls to $300.00.")
    expect(user.price_alerts.active.count).to eq(2)
  end
end
