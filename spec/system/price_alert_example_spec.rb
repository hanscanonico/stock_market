# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The example of a price alert" do
  include ActiveSupport::Testing::TimeHelpers

  let(:days) { NewYorkSession.trading_days(Date.new(2026, 9, 25)..Date.new(2026, 12, 23)) }

  # Closes go from $100 to $125, on October 30, and back.
  before do
    travel_to Time.utc(2026, 12, 24, 12)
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
        expect(page).to have_css(heading, text: "If you had set an alert on Tesla on September 25").and have_text("Email on ")
        click_button "Set this alert now"
      end

      expect(page).to have_current_path(new_user_registration_path)
      expect(page).to have_text("It will be waiting for you.")
    end
  end

  it "takes a visitor from the price of a share to an alert on that share", :aggregate_failures, :js do
    visit "/instruments/TSLA"
    click_link "Add alert"

    expect(page).to have_current_path(%r{/instruments/TSLA#price-alert\z}, url: true)
    within("#price-alert") do
      expect(page).to have_css("h2", text: "Get an email when Tesla reaches your price")
      expect(page).to have_css("h3", text: "If you had set an alert on September 25")
      find_by_id("example_price").send_keys(:end, :arrow_left)
      expect(page).to have_text("Email on October 30")
      click_button "Set this alert now"
    end

    expect(page).to have_css("h1", text: "Create a free account").and have_text("It will be waiting for you.")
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
