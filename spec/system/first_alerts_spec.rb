# frozen_string_literal: true

require "rails_helper"

RSpec.describe "My alerts before the first one" do
  let(:user) { create(:user, :pro) }
  let(:stock) { create(:stock, symbol: "TSLA") }
  let(:days) { NewYorkSession.trading_days(Date.new(2026, 9, 25)..Date.new(2026, 12, 23)) }

  # Closes go from $100 to $125, on October 30, and back.
  before do
    seed_asset_values(stock, days) do |_, i|
      close = 100 + [i, 50 - i].min.clamp(0, 25)
      { close: close, high: close + 1, low: close - 1 }
    end
  end

  context "with a slider to move", :js do
    before { login_as(user, scope: :user) }

    it "starts from an example, whose price is on the form", :aggregate_failures do
      visit indicator_alerts_path

      within("#price-alerts .alert-example") do
        expect(page).to have_css("h3", text: "If you had set an alert on Tesla on September 25")
        find_by_id("example_price").send_keys(:end, :arrow_left)
        expect(page).to have_text("Email on October 30")
        click_button "Set this alert now"
      end
      expect(page).to have_css("h1", text: "New price alert").and have_field("Price to reach", with: "126")
    end

    it "starts from the examples again once the last alert is deleted", :aggregate_failures do
      create(:indicator_alert, user: user, asset: stock)
      visit indicator_alerts_path
      accept_confirm { click_button "Delete" }

      expect(page).to have_css("#price-alerts .alert-example").and have_css("#indicator-alerts .stock-alert", count: 4)
      expect(page).to have_css("p:focus", text: "You have no indicator alerts.")
    end
  end

  context "without a script" do
    before do
      driven_by(:rack_test)
      login_as(user, scope: :user)
    end

    it "offers four classics on indicators, each with its form filled in", :aggregate_failures do
      visit indicator_alerts_path
      within("#indicator-alerts") do
        expect(page).to have_text("You have no indicator alerts. Here are four classics.").and have_text("at the close of Dec 23, 2026")
        expect(page).to have_css(".stock-alert", count: 4)
        click_link "Set this alert, RSI rises above 70"
      end
      expect(page).to have_css("h1", text: "New indicator alert").and have_field("Value", with: "70")
    end

    it "shows what Pro adds to a member without an alert left" do
      user.update!(plan: "free", pro_trial_ends_at: 1.day.ago)
      create(:price_alert, user: user, asset: stock)
      visit indicator_alerts_path
      click_link "Set this alert, RSI rises above 70 Pro"

      expect(page).to have_current_path(new_subscription_path)
    end

    it "keeps the example off the page of a member who has an alert of either kind", :aggregate_failures do
      alert = create(:indicator_alert, user: user, asset: stock)
      visit indicator_alerts_path
      expect(page).to have_css(".alert-row", count: 1).and have_no_css(".alert-example, .stock-alert")

      alert.destroy!
      create(:price_alert, user: user, asset: stock)
      visit indicator_alerts_path
      expect(page).to have_css(".alert-row", count: 1).and have_no_css(".alert-example")
      expect(page).to have_css(".stock-alert", count: 4)
    end
  end
end
