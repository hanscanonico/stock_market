# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The example of a price alert" do
  let(:days) { NewYorkSession.trading_days(Date.new(2026, 9, 25)..Date.new(2026, 12, 23)) }

  # Closes go from $100 to $125, on October 30, and back.
  before do
    seed_asset_values(create(:stock, symbol: "TSLA"), days) do |_, i|
      close = 100 + [i, 50 - i].min.clamp(0, 25)
      { close: close, high: close + 1, low: close - 1 }
    end
  end

  it "leads from the home page to all the alerts" do
    driven_by(:rack_test)
    visit "/"
    click_link "All the alerts you can set"

    expect(page).to have_current_path(stock_alerts_path)
  end

  { "/" => "h3", "/stock-alerts" => "h2" }.each do |path, heading|
    it "takes a visitor from #{path} to a new account, where the alert waits", :aggregate_failures do
      driven_by(:rack_test)
      visit path

      within(".alert-example") do
        expect(page).to have_css(heading, text: "An alert on Tesla, set on September 25").and have_text("Email on ")
        click_button "Set this alert now"
      end

      expect(page).to have_current_path(new_user_registration_path)
      expect(page).to have_text("It will be waiting for you.")
    end
  end

  it "moves the email with the price", :aggregate_failures, :js do
    visit root_path

    within(".alert-example") do
      slider = find_by_id("example_price")
      slider.send_keys(:end)
      expect(page).to have_text("Not reached yet").and have_css(".alert-example-price", text: "$127")
      expect(page).to have_no_css(".alert-example-mark")

      slider.send_keys(:arrow_left)
      expect(page).to have_text("Email on October 30").and have_css(".alert-example-price", text: "$126")
      expect(page).to have_css(".alert-example-mark")
      expect(slider["aria-valuetext"]).to eq("$126, Email on October 30")
    end
  end
end
