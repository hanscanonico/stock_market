# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alerts at the levels that the index pages name" do
  let!(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:member) { create(:user) }

  before do
    driven_by(:rack_test)
    days = NewYorkSession.trading_days(Date.new(2025, 1, 2)..Date.new(2026, 11, 30)).last(300)
    seed_asset_values(index, days) { |_day, i| { open: 900, close: i < 220 ? 900 + (i * 4) : 1780 - ((i - 220) * 10) } }
    index.refresh_price_cache!
  end

  it "keeps the level for a visitor who signs up first", :aggregate_failures do
    visit "/market-milestones"
    click_link "Get an alert at 2,000 points"

    expect(page).to have_current_path(new_user_registration_path).and have_text("Create a free account to save this alert.")
    visit new_user_session_path
    fill_in "user[email]", with: member.email
    fill_in "user[password]", with: member.password
    within("main") { click_button "Sign in" }
    expect(page).to have_field("Price to reach", with: "2000")
  end

  it "opens the form of the next cross, filled in", :aggregate_failures do
    login_as(member, scope: :user)
    visit "/golden-death-crosses"
    click_link "Get an alert at the next golden cross"

    expect(page).to have_current_path(new_indicator_alert_path, ignore_query: true)
    expect(page).to have_text("Filled in for you: SMA (50) crosses above SMA (200).")
  end

  context "with a member without an alert left" do
    before do
      create(:price_alert, user: member)
      login_as(member, scope: :user)
    end

    it "opens the form, which offers the free trial of Pro and keeps the level", :aggregate_failures do
      visit "/market-milestones"
      click_link "Get an alert at 2,000 points"
      click_button "Try Pro free for 7 days"

      expect(page).to have_text("Your free Pro trial is on until")
      expect(page).to have_field("Price to reach", with: "2000")
    end

    it "shows what Pro adds once that trial is taken" do
      member.update!(pro_trial_ends_at: 1.day.ago)
      visit "/market-milestones"
      click_link "Get an alert at 2,000 points Pro"

      expect(page).to have_current_path(new_subscription_path)
    end
  end
end
